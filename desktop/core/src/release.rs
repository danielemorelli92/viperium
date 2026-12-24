//! New versions of the addon: which one to take, whether it is really ours and
//! how to put it in place.

use crate::{io, Result};
use base64::Engine;
use serde::Deserialize;
use std::fs;
use std::io::Read;
use std::path::Path;

pub const FOLDER: &str = "Viperium";
const LARGEST_FILE: u64 = 16 * 1024 * 1024;
const LARGEST_ARCHIVE: u64 = 256 * 1024 * 1024;

#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord)]
pub struct Version(pub u32, pub u32, pub u32);

impl Version {
    pub fn parse(text: &str) -> Option<Version> {
        let mut parts = text.split('.').map(|part| {
            let digits = !part.is_empty() && part.len() <= 4 && part.bytes().all(|b| b.is_ascii_digit());
            digits.then(|| part.parse().ok()).flatten()
        });
        let version = Version(parts.next()??, parts.next()??, parts.next()??);
        parts.next().is_none().then_some(version)
    }
}

impl std::fmt::Display for Version {
    fn fmt(&self, f: &mut std::fmt::Formatter) -> std::fmt::Result {
        write!(f, "{}.{}.{}", self.0, self.1, self.2)
    }
}

/// One version published on GitHub.
#[derive(Clone, Debug, PartialEq)]
pub struct Offer {
    pub version: Version,
    pub archive: String,
    pub signature: String,
    /// Published for the testers only.
    pub trial: bool,
    /// Why the version is suspended. The owner writes `SOSPESA: reason` as the
    /// title of the release.
    pub suspended: Option<String>,
    /// The first lines of the release notes.
    pub notes: Vec<String>,
    /// The file that the updater of the app reads.
    pub app: Option<String>,
}

/// Reads the list of GitHub releases, newest version first. A release without
/// the package and its signature is skipped.
pub fn read_offers(body: &str) -> Result<Vec<Offer>> {
    #[derive(Deserialize)]
    struct Release {
        name: Option<String>,
        body: Option<String>,
        #[serde(default)]
        draft: bool,
        #[serde(default)]
        prerelease: bool,
        #[serde(default)]
        assets: Vec<Asset>,
    }
    #[derive(Deserialize)]
    struct Asset {
        name: String,
        browser_download_url: String,
    }
    let releases: Vec<Release> =
        serde_json::from_str(body).map_err(|e| format!("Risposta di GitHub non leggibile: {e}"))?;
    let mut offers: Vec<Offer> = releases
        .into_iter()
        .filter(|release| !release.draft)
        .filter_map(|release| {
            let url = |name: &str| {
                release
                    .assets
                    .iter()
                    .find(|asset| asset.name == name && asset.browser_download_url.starts_with("https://github.com/"))
                    .map(|asset| asset.browser_download_url.clone())
            };
            let (name, version) = release.assets.iter().find_map(|asset| {
                let version = asset.name.strip_prefix("Viperium-")?.strip_suffix(".zip")?;
                Some((asset.name.as_str(), Version::parse(version)?))
            })?;
            Some(Offer {
                version,
                archive: url(name)?,
                signature: url(&format!("{name}.sig"))?,
                trial: release.prerelease,
                suspended: release.name.as_deref().and_then(suspension),
                notes: notes(release.body.as_deref().unwrap_or_default()),
                app: url("latest.json"),
            })
        })
        .collect();
    offers.sort_by_key(|offer| std::cmp::Reverse(offer.version));
    Ok(offers)
}

/// The newest version that may be installed. Until a stable one is published,
/// everybody gets the trial versions.
pub fn best(offers: &[Offer], trials: bool) -> Option<&Offer> {
    let trials = trials || offers.iter().all(|offer| offer.trial);
    offers.iter().find(|offer| offer.suspended.is_none() && (trials || !offer.trial))
}

fn suspension(title: &str) -> Option<String> {
    const MARK: &str = "SOSPESA";
    let title = title.trim();
    if !title.get(..MARK.len())?.eq_ignore_ascii_case(MARK) {
        return None;
    }
    let reason = title[MARK.len()..].trim_start_matches([':', '-', ' ']);
    Some(reason.chars().filter(|c| !c.is_control()).take(200).collect())
}

fn notes(body: &str) -> Vec<String> {
    body.lines()
        .map(str::trim)
        .filter(|line| !line.starts_with(['#', '<']))
        .map(|line| line.trim_start_matches(['-', '*', ' ']))
        .filter(|line| !line.is_empty())
        .take(2)
        .map(|line| line.chars().take(200).collect())
        .collect()
}

/// The version of the addon in place, or `None` when it is missing.
pub fn installed(addons: &Path) -> Option<Version> {
    let toc = fs::read_to_string(addons.join(FOLDER).join("Viperium.toc")).ok()?;
    toc_version(&toc)
}

fn toc_version(toc: &str) -> Option<Version> {
    toc.lines().find_map(|line| Version::parse(line.trim().strip_prefix("## Version:")?.trim()))
}

/// Checks the signature of the package. Key and signature have the format of
/// the Tauri tools: a minisign file in base64.
pub fn verify(archive: &[u8], signature: &str, key: &str) -> Result<()> {
    let decode = |text: &str| {
        let bytes = base64::engine::general_purpose::STANDARD.decode(text.trim()).ok()?;
        String::from_utf8(bytes).ok()
    };
    let refused = || "La firma della nuova versione non è valida: non è stata installata".to_string();
    let key = decode(key).ok_or_else(refused)?;
    let key = minisign_verify::PublicKey::decode(&key).map_err(|_| refused())?;
    let signature = decode(signature).ok_or_else(refused)?;
    let signature = minisign_verify::Signature::decode(&signature).map_err(|_| refused())?;
    key.verify(archive, &signature, false).map_err(|_| refused())
}

fn development(target: &Path) -> bool {
    let linked = fs::symlink_metadata(target).is_ok_and(|m| m.file_type().is_symlink());
    linked || target.join(".git").exists()
}

/// Takes the addon out of the game.
pub fn uninstall(addons: &Path) -> Result<()> {
    let target = addons.join(FOLDER);
    if development(&target) {
        return Err("La cartella di Viperium è una copia di sviluppo: non la tolgo".into());
    }
    // Moved away first: a file in use stops the removal before it starts.
    let old = addons.join("Viperium.vecchio");
    if target.exists() {
        clear(&old)?;
        fs::rename(&target, &old).map_err(|e| io("La cartella dell'addon è in uso", e))?;
    }
    clear(&old)
}

/// Replaces the addon with a verified package. The old folder comes back if
/// anything fails. The caller makes sure that the game is closed.
pub fn install(archive: &[u8], expected: Version, addons: &Path) -> Result<()> {
    let target = addons.join(FOLDER);
    if development(&target) {
        return Err("La cartella di Viperium è una copia di sviluppo: non la aggiorno".into());
    }
    fs::create_dir_all(addons).map_err(|e| io("Cartella degli addon", e))?;
    // Names without a TOC of their own, so the game ignores leftovers.
    let (fresh, old) = (addons.join("Viperium.nuovo"), addons.join("Viperium.vecchio"));
    clear(&fresh)?;
    if old.exists() {
        if target.exists() {
            clear(&old)?;
        } else {
            // A previous update stopped halfway.
            fs::rename(&old, &target).map_err(|e| io("Ripristino dell'addon", e))?;
        }
    }
    let result = extract(archive, expected, &fresh);
    if result.is_err() {
        let _ = clear(&fresh);
        return result;
    }
    let had = target.exists();
    if had {
        fs::rename(&target, &old).map_err(|e| {
            let _ = clear(&fresh);
            io("La cartella dell'addon è in uso", e)
        })?;
    }
    if let Err(e) = fs::rename(&fresh, &target) {
        if had {
            let _ = fs::rename(&old, &target);
        }
        let _ = clear(&fresh);
        return Err(io("Installazione dell'addon", e));
    }
    let _ = clear(&old);
    Ok(())
}

fn clear(folder: &Path) -> Result<()> {
    match fs::remove_dir_all(folder) {
        Err(e) if e.kind() != std::io::ErrorKind::NotFound => Err(io("Pulizia della cartella", e)),
        _ => Ok(()),
    }
}

fn extract(archive: &[u8], expected: Version, folder: &Path) -> Result<()> {
    let damaged = |e: zip::result::ZipError| format!("Pacchetto dell'addon danneggiato: {e}");
    let mut zip = zip::ZipArchive::new(std::io::Cursor::new(archive)).map_err(damaged)?;
    fs::create_dir_all(folder).map_err(|e| io("Cartella dell'addon", e))?;
    let mut total = 0;
    let mut version = None;
    for index in 0..zip.len() {
        let mut entry = zip.by_index(index).map_err(damaged)?;
        let path = entry.name().to_string();
        let name = path.strip_prefix("Viperium/").unwrap_or_default();
        let known = [".lua", ".tga", ".toc", ".xml"].iter().any(|end| name.ends_with(end));
        let plain = name.bytes().all(|b| b.is_ascii_alphanumeric() || matches!(b, b'_' | b'.'));
        if !known || !plain || name.starts_with('.') || !entry.is_file() {
            return Err(format!("Pacchetto dell'addon con un file inatteso: {path}"));
        }
        let mut content = Vec::new();
        entry
            .by_ref()
            .take(LARGEST_FILE + 1)
            .read_to_end(&mut content)
            .map_err(|e| io("Pacchetto dell'addon danneggiato", e))?;
        total += content.len() as u64;
        if content.len() as u64 > LARGEST_FILE || total > LARGEST_ARCHIVE {
            return Err("Pacchetto dell'addon troppo grande".into());
        }
        if name == "Viperium.toc" {
            version = toc_version(&String::from_utf8_lossy(&content));
        }
        fs::write(folder.join(name), content).map_err(|e| io("Scrittura dell'addon", e))?;
    }
    if version != Some(expected) {
        return Err("Il pacchetto non contiene la versione annunciata".into());
    }
    Ok(())
}

#[cfg(test)]
pub(crate) mod tests {
    use super::*;
    use std::io::{Cursor, Write};

    fn package(files: &[(&str, &str)]) -> Vec<u8> {
        let mut zip = zip::ZipWriter::new(Cursor::new(Vec::new()));
        for (name, content) in files {
            zip.start_file(*name, zip::write::SimpleFileOptions::default()).unwrap();
            zip.write_all(content.as_bytes()).unwrap();
        }
        zip.finish().unwrap().into_inner()
    }

    pub(crate) fn addon(version: &str) -> Vec<u8> {
        let toc = format!("## Interface: 16001\r\n## Version: {version}\r\n");
        package(&[("Viperium/Viperium.toc", &toc), ("Viperium/Base.lua", version)])
    }

    #[test]
    fn versions_compare_by_number() {
        assert!(Version::parse("3.10.0") > Version::parse("3.9.12"));
        for bad in ["3.4", "3.4.1.0", "3.4.x", "3.4.-1", "v3.4.1", "", "3.4.1-rc"] {
            assert_eq!(Version::parse(bad), None, "{bad}");
        }
    }

    #[test]
    fn offers_need_package_and_signature_and_skip_suspended_versions() {
        let row = |version: &str, more: &str, host: &str, signed: bool| {
            let mut names = vec![format!("Viperium-{version}.zip"), "latest.json".into()];
            if signed {
                names.push(format!("Viperium-{version}.zip.sig"));
            }
            let assets: Vec<_> = names
                .iter()
                .map(|name| format!(r#"{{"name":"{name}","browser_download_url":"https://{host}/o/r/releases/download/v/{name}"}}"#))
                .collect();
            format!(r#"{{"body":" ## Novità\n\n- Una\n- Due"{more},"assets":[{}]}}"#, assets.join(","))
        };
        let body = format!(
            "[{}]",
            [
                row("3.5.0", "", "github.com", true),
                row("3.10.0", r#","prerelease":true"#, "github.com", true),
                row("3.6.0", r#","name":"Sospesa: il calendario non si apre""#, "github.com", true),
                row("3.7.0", "", "github.com", false),
                row("3.8.0", "", "example.com", true),
                row("3.9.0", r#","draft":true"#, "github.com", true),
                r#"{"name":null,"body":null,"assets":[]}"#.to_string(),
            ]
            .join(",")
        );
        let offers = read_offers(&body).unwrap();
        let versions: Vec<_> = offers.iter().map(|offer| offer.version).collect();
        assert_eq!(versions, [Version(3, 10, 0), Version(3, 6, 0), Version(3, 5, 0)]);
        assert_eq!(best(&offers, false).unwrap().version, Version(3, 5, 0));
        assert_eq!(best(&offers, true).unwrap().version, Version(3, 10, 0));
        assert_eq!(best(&offers[..1], false).unwrap().version, Version(3, 10, 0));
        assert_eq!(offers[1].suspended.as_deref(), Some("il calendario non si apre"));
        assert_eq!(offers[0].notes, ["Una", "Due"]);
        assert!(offers[0].app.as_ref().unwrap().ends_with("/latest.json"));
        assert!(read_offers("{}").is_err());
    }

    fn encode(text: String) -> String {
        base64::engine::general_purpose::STANDARD.encode(text)
    }

    /// Signs with a new key. Returns the signature and the public key.
    pub(crate) fn signed(archive: &[u8]) -> (String, String) {
        let pair = minisign::KeyPair::generate_unencrypted_keypair().unwrap();
        let signature = minisign::sign(None, &pair.sk, Cursor::new(archive), None, None).unwrap();
        (encode(signature.into_string()), encode(pair.pk.to_box().unwrap().into_string()))
    }

    #[test]
    fn only_our_key_signs_an_update() {
        let archive = addon("3.5.0");
        let (signature, key) = signed(&archive);
        let (foreign, _) = signed(&archive);
        verify(&archive, &signature, &key).unwrap();
        assert!(verify(&archive, &foreign, &key).is_err());
        assert!(verify(&addon("3.5.1"), &signature, &key).is_err());
        assert!(verify(&archive, "", &key).is_err());
        assert!(verify(&archive, &signature, "").is_err());
    }

    /// Made with `cargo tauri signer`, as the release workflow does.
    #[test]
    fn reads_the_signatures_of_the_tauri_tools() {
        const KEY: &str = "dW50cnVzdGVkIGNvbW1lbnQ6IG1pbmlzaWduIHB1YmxpYyBrZXk6IDY1OEQwRTU1NEU4RjhGMDcKUldRSGo0OU9WUTZOWmFIS2pteUVuRmxkd08vRzEwZ1oyalN5QndjVVpSYjJNNFhZU3FiclNhaC8K";
        const SIGNATURE: &str = "dW50cnVzdGVkIGNvbW1lbnQ6IHNpZ25hdHVyZSBmcm9tIHRhdXJpIHNlY3JldCBrZXkKUlVRSGo0OU9WUTZOWmZLdXpMNmFoL2Zua1VQV2ZwUVpTbE8wQzAyeGoyRG4zMW1nelBteVkydEFkRDJuL0k0SmREMTRxUnVocnZOTjRzL29XV1poTlYzRGpYd0NLZHBKbFFVPQp0cnVzdGVkIGNvbW1lbnQ6IHRpbWVzdGFtcDoxNzk4MDcwNDY4CWZpbGU6YS56aXAKanNrekFCRTZZcFc2NkxGRU9DVGJ0T084OTRpRG5vTXA4YUQrRExjR2hnVjFUdkx0QmpuNTFGY1NXYk9HbThLUzV1Rkt4a25TejhQeERrb0M0clZwQVE9PQo=";
        verify(b"ciao\n", SIGNATURE, KEY).unwrap();
        assert!(verify(b"ciao", SIGNATURE, KEY).is_err());
    }

    #[test]
    fn installs_replaces_and_keeps_the_old_addon_on_failure() {
        let addons = tempfile::tempdir().unwrap();
        let path = addons.path();
        assert_eq!(installed(path), None);
        install(&addon("3.4.1"), Version(3, 4, 1), path).unwrap();
        fs::write(path.join("Viperium/Removed.lua"), "").unwrap();
        install(&addon("3.5.0"), Version(3, 5, 0), path).unwrap();
        assert_eq!(installed(path), Some(Version(3, 5, 0)));
        assert!(!path.join("Viperium/Removed.lua").exists());
        let toc = "## Version: 3.6.0";
        for (bad, version) in [
            (addon("3.6.0"), Version(3, 7, 0)),
            (package(&[("Viperium/Viperium.toc", toc), ("Viperium/../../evil.lua", "")]), Version(3, 6, 0)),
            (package(&[("Viperium/Viperium.toc", toc), ("Altro/x.lua", "")]), Version(3, 6, 0)),
            (package(&[("Viperium/Viperium.toc", toc), ("Viperium/x.exe", "")]), Version(3, 6, 0)),
            (b"not a zip".to_vec(), Version(3, 6, 0)),
        ] {
            assert!(install(&bad, version, path).is_err());
            assert_eq!(installed(path), Some(Version(3, 5, 0)));
        }
        let names: Vec<_> = fs::read_dir(path).unwrap().map(|e| e.unwrap().file_name()).collect();
        assert_eq!(names, ["Viperium"]);
        uninstall(path).unwrap();
        uninstall(path).unwrap();
        assert_eq!(fs::read_dir(path).unwrap().count(), 0);
    }

    #[test]
    fn recovers_an_interrupted_update_and_skips_a_development_copy() {
        let addons = tempfile::tempdir().unwrap();
        let path = addons.path();
        install(&addon("3.4.1"), Version(3, 4, 1), path).unwrap();
        fs::rename(path.join("Viperium"), path.join("Viperium.vecchio")).unwrap();
        assert!(install(b"broken", Version(3, 5, 0), path).is_err());
        assert_eq!(installed(path), Some(Version(3, 4, 1)));
        fs::create_dir(path.join("Viperium/.git")).unwrap();
        assert!(uninstall(path).is_err());
        assert!(install(&addon("3.5.0"), Version(3, 5, 0), path).is_err());
        assert_eq!(installed(path), Some(Version(3, 4, 1)));
    }
}
