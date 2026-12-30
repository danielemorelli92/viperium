//! New versions of the addon: which one to take, whether it is really ours and
//! how to put it in place.

use crate::{feed, io, Result};
use base64::Engine;
use serde::Deserialize;
use std::collections::{BTreeMap, BTreeSet};
use std::fs;
use std::io::Read;
use std::path::{Path, PathBuf};

pub const FOLDER: &str = "Viperium";
/// The addon with the data of the game. Until 3.20 they were inside Viperium.
pub const DATA: &str = "ViperiumDB";
/// Inside a folder of the addon: the pictures of the version before, kept
/// because the game was open. The game ignores the file.
const KEPT: &str = "Precedenti.txt";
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
    /// The same version as two folders, Viperium and ViperiumDB, with its
    /// signature. `archive` has everything in Viperium, because the app up to
    /// 0.2.9 refuses any other folder.
    pub split: Option<(String, String)>,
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
                split: url(&format!("Viperium-{version}-split.zip"))
                    .zip(url(&format!("Viperium-{version}-split.zip.sig"))),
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
    folder_version(addons, FOLDER)
}

/// The version of ViperiumDB in place, or `None` when it is missing.
pub fn data_installed(addons: &Path) -> Option<Version> {
    folder_version(addons, DATA)
}

fn folder_version(addons: &Path, name: &str) -> Option<Version> {
    let toc = fs::read_to_string(addons.join(name).join(format!("{name}.toc"))).ok()?;
    toc_version(&toc)
}

/// The files that the game finds only when it starts: those in the lists of the
/// addon and the pictures.
pub fn listed(addons: &Path) -> BTreeSet<String> {
    let mut files = BTreeSet::new();
    for name in [FOLDER, DATA] {
        let toc = fs::read_to_string(addons.join(name).join(format!("{name}.toc"))).unwrap_or_default();
        let lines = toc.lines().map(str::trim).filter(|line| !line.is_empty() && !line.starts_with('#'));
        files.extend(lines.map(|line| format!("{name}/{line}")));
        files.extend(pictures(&addons.join(name)).into_iter().map(|file| format!("{name}/{file}")));
    }
    files
}

fn picture(name: &str) -> bool {
    [".tga", ".blp"].iter().any(|end| name.ends_with(end)) && plain(name)
}

/// A name that stays in its folder.
fn plain(name: &str) -> bool {
    !name.starts_with('.') && name.bytes().all(|b| b.is_ascii_alphanumeric() || matches!(b, b'_' | b'.'))
}

fn pictures(folder: &Path) -> Vec<String> {
    let entries = fs::read_dir(folder).into_iter().flatten().flatten();
    entries
        .filter(|entry| entry.file_type().is_ok_and(|kind| kind.is_file()))
        .filter_map(|entry| entry.file_name().into_string().ok())
        .filter(|name| picture(name))
        .collect()
}

/// The version that is running asks for its pictures until the next `/reload`:
/// without them the game draws green squares. Those that the new version no
/// longer has stay beside it until `tidy`.
fn keep_pictures(addons: &Path, name: &str) -> Result<()> {
    let (current, fresh) = (addons.join(name), fresh(addons, name));
    let kept: Vec<_> = pictures(&current).into_iter().filter(|file| !fresh.join(file).exists()).collect();
    if kept.is_empty() {
        return Ok(());
    }
    for file in &kept {
        fs::copy(current.join(file), fresh.join(file)).map_err(|e| io("Scrittura dell'addon", e))?;
    }
    fs::write(fresh.join(KEPT), kept.join("\n")).map_err(|e| io("Scrittura dell'addon", e))
}

/// Removes the pictures kept for a game that is now closed.
pub fn tidy(addons: &Path) -> Result<()> {
    let lists = [FOLDER, DATA].map(|name| addons.join(name).join(KEPT));
    if !lists.iter().any(|list| list.exists()) || development(addons) {
        return Ok(());
    }
    let _turn = Turn::take(addons)?;
    for list in lists {
        let Ok(kept) = fs::read_to_string(&list) else { continue };
        for file in kept.lines().filter(|file| picture(file)) {
            match fs::remove_file(list.with_file_name(file)) {
                Err(e) if e.kind() != std::io::ErrorKind::NotFound => return Err(io("Pulizia della cartella", e)),
                _ => {}
            }
        }
        fs::remove_file(&list).map_err(|e| io("Pulizia della cartella", e))?;
    }
    Ok(())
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

/// A folder that belongs to who develops the addon is never touched.
pub fn development(addons: &Path) -> bool {
    [FOLDER, DATA].iter().any(|name| development_folder(&addons.join(name)))
}

fn development_folder(target: &Path) -> bool {
    let linked = fs::symlink_metadata(target).is_ok_and(|m| m.file_type().is_symlink());
    linked || target.join(".git").exists()
}

/// Refuses the folder of who develops the addon, also before a download.
pub fn replaceable(addons: &Path) -> Result<()> {
    if development(addons) {
        return Err("La cartella di Viperium è una copia di sviluppo: non la aggiorno".into());
    }
    Ok(())
}

/// Held by who changes the folders of the addon. Two copies of the app may run
/// together, from GitHub and from the Store or for two users of the PC: in the
/// same folder they would leave an addon with files missing.
struct Turn {
    path: PathBuf,
    /// Closed after `drop`, which frees the turn.
    _file: fs::File,
}

impl Turn {
    fn take(addons: &Path) -> Result<Turn> {
        let path = addons.join(format!("{FOLDER}.turno"));
        let file = fs::File::options()
            .write(true)
            .create(true)
            .truncate(false)
            .open(&path)
            .map_err(|e| io("Cartella degli addon", e))?;
        match file.try_lock() {
            Err(fs::TryLockError::WouldBlock) => {
                Err("Un'altra copia dell'app sta cambiando l'addon: riprova tra poco".into())
            }
            // A disk that knows no locks works without.
            _ => Ok(Turn { path, _file: file }),
        }
    }
}

impl Drop for Turn {
    fn drop(&mut self) {
        let _ = fs::remove_file(&self.path);
    }
}

/// Takes the addon out of the game.
pub fn uninstall(addons: &Path) -> Result<()> {
    if development(addons) {
        return Err("La cartella di Viperium è una copia di sviluppo: non la tolgo".into());
    }
    if !addons.is_dir() {
        return Ok(());
    }
    let _turn = Turn::take(addons)?;
    for name in [FOLDER, DATA] {
        let (target, gone) = (addons.join(name), gone(addons, name));
        clear(&old(addons, name))?;
        clear(&gone)?;
        // Moved away first: a file in use stops the removal before it starts.
        if target.exists() {
            fs::rename(&target, &gone).map_err(|e| io("La cartella dell'addon è in uso", e))?;
        }
        clear(&gone)?;
    }
    Ok(())
}

// Names without a TOC of their own, so the game ignores leftovers.
fn fresh(addons: &Path, name: &str) -> PathBuf {
    addons.join(format!("{name}.nuovo"))
}

fn old(addons: &Path, name: &str) -> PathBuf {
    addons.join(format!("{name}.vecchio"))
}

/// Not `old`: what is left of an uninstalled addon is never put back.
fn gone(addons: &Path, name: &str) -> PathBuf {
    addons.join(format!("{name}.tolto"))
}

/// Puts back an addon that has nothing in its place, because the PC stopped in
/// the middle of an update.
pub fn recover(addons: &Path) -> Result<()> {
    if ![FOLDER, DATA].iter().any(|name| interrupted(addons, name)) {
        return Ok(());
    }
    let _turn = Turn::take(addons)?;
    put_back(addons)
}

fn interrupted(addons: &Path, name: &str) -> bool {
    !addons.join(name).exists() && old(addons, name).exists()
}

fn put_back(addons: &Path) -> Result<()> {
    for name in [FOLDER, DATA] {
        if interrupted(addons, name) {
            fs::rename(old(addons, name), addons.join(name)).map_err(|e| io("Ripristino dell'addon", e))?;
        }
    }
    Ok(())
}

/// Replaces the addon with a verified package, of one folder or two. The old
/// folders come back if anything fails. With the game open the pictures of the
/// old version stay.
pub fn install(archive: &[u8], expected: Version, addons: &Path, playing: bool) -> Result<()> {
    replaceable(addons)?;
    fs::create_dir_all(addons).map_err(|e| io("Cartella degli addon", e))?;
    let _turn = Turn::take(addons)?;
    put_back(addons)?;
    for name in [FOLDER, DATA] {
        clear(&fresh(addons, name))?;
        clear(&old(addons, name))?;
        let _ = clear(&gone(addons, name));
    }
    let result = extract(archive, expected, addons).and_then(|()| {
        for name in [FOLDER, DATA] {
            if playing && fresh(addons, name).exists() {
                keep_pictures(addons, name)?;
            }
        }
        if fresh(addons, DATA).exists() {
            feed::carry(addons, &fresh(addons, DATA))?;
            // The data first: alone they do nothing.
            swap(addons, DATA)?;
            if let Err(e) = swap(addons, FOLDER) {
                let _ = undo(addons, DATA);
                return Err(e);
            }
            let _ = feed::remove_old(addons);
        } else {
            swap(addons, FOLDER)?;
        }
        Ok(())
    });
    for name in [FOLDER, DATA] {
        let _ = clear(&fresh(addons, name));
        if addons.join(name).exists() {
            let _ = clear(&old(addons, name));
        }
    }
    result
}

/// Puts the new folder in place and keeps the old one aside.
fn swap(addons: &Path, name: &str) -> Result<()> {
    let target = addons.join(name);
    if target.exists() {
        fs::rename(&target, old(addons, name)).map_err(|e| io("La cartella dell'addon è in uso", e))?;
    }
    fs::rename(fresh(addons, name), &target).map_err(|e| {
        let _ = undo(addons, name);
        io("Installazione dell'addon", e)
    })
}

/// The folder as it was before `swap`: the old one, or none.
fn undo(addons: &Path, name: &str) -> Result<()> {
    let (target, old) = (addons.join(name), old(addons, name));
    clear(&target)?;
    if old.exists() {
        fs::rename(&old, &target).map_err(|e| io("Ripristino dell'addon", e))?;
    }
    Ok(())
}

fn clear(folder: &Path) -> Result<()> {
    match fs::remove_dir_all(folder) {
        Err(e) if e.kind() != std::io::ErrorKind::NotFound => Err(io("Pulizia della cartella", e)),
        _ => Ok(()),
    }
}

/// Unpacks into the `fresh` folders.
fn extract(archive: &[u8], expected: Version, addons: &Path) -> Result<()> {
    let damaged = |e: zip::result::ZipError| format!("Pacchetto dell'addon danneggiato: {e}");
    let mut zip = zip::ZipArchive::new(std::io::Cursor::new(archive)).map_err(damaged)?;
    let mut total = 0;
    let mut versions = BTreeMap::from([(FOLDER, None)]);
    for index in 0..zip.len() {
        let mut entry = zip.by_index(index).map_err(damaged)?;
        let path = entry.name().to_string();
        let (folder, name) = match path.split_once('/') {
            Some((FOLDER, name)) => (FOLDER, name),
            Some((DATA, name)) => (DATA, name),
            _ => (FOLDER, ""),
        };
        let known = [".lua", ".tga", ".blp", ".toc", ".xml"].iter().any(|end| name.ends_with(end));
        if !known || !plain(name) || !entry.is_file() {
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
        let version = versions.entry(folder).or_default();
        if name.strip_suffix(".toc") == Some(folder) {
            *version = toc_version(&String::from_utf8_lossy(&content));
        }
        let place = fresh(addons, folder);
        fs::create_dir_all(&place).map_err(|e| io("Cartella dell'addon", e))?;
        fs::write(place.join(name), content).map_err(|e| io("Scrittura dell'addon", e))?;
    }
    if versions.values().any(|version| *version != Some(expected)) {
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
        let toc = format!("## Interface: 16001\r\n## Version: {version}\r\nBase.lua\r\n");
        package(&[
            ("Viperium/Viperium.toc", &toc),
            ("Viperium/Base.lua", version),
            ("Viperium/Emblem.tga", ""),
            ("Viperium/GuildFire.blp", "BLP2"),
        ])
    }

    /// The same addon with its data in ViperiumDB.
    pub(crate) fn split_addon(version: &str, data: &str) -> Vec<u8> {
        let toc = |version| format!("## Version: {version}\n");
        package(&[
            ("Viperium/Viperium.toc", &toc(version)),
            ("Viperium/Base.lua", version),
            ("ViperiumDB/ViperiumDB.toc", &toc(data)),
            ("ViperiumDB/App.lua", "-- vuoto"),
        ])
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
        assert!(offers.iter().all(|offer| offer.split.is_none()));
        assert!(offers[0].app.as_ref().unwrap().ends_with("/latest.json"));
        assert!(read_offers("{}").is_err());
    }

    #[test]
    fn an_offer_has_two_folders_only_with_their_signature() {
        let row = |names: &[&str]| {
            let assets: Vec<_> = names
                .iter()
                .map(|name| format!(r#"{{"name":"{name}","browser_download_url":"https://github.com/o/{name}"}}"#))
                .collect();
            format!(r#"[{{"assets":[{}]}}]"#, assets.join(","))
        };
        // GitHub may list the package of two folders before the other one.
        let names = ["Viperium-3.21.0-split.zip", "Viperium-3.21.0-split.zip.sig", "Viperium-3.21.0.zip", "Viperium-3.21.0.zip.sig"];
        let offer = &read_offers(&row(&names)).unwrap()[0];
        assert!(offer.archive.ends_with("/Viperium-3.21.0.zip"));
        assert!(offer.split.as_ref().unwrap().0.ends_with("-split.zip"));
        assert_eq!(read_offers(&row(&[names[0], names[2], names[3]])).unwrap()[0].split, None);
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
        install(&addon("3.4.1"), Version(3, 4, 1), path, false).unwrap();
        fs::write(path.join("Viperium/Removed.lua"), "").unwrap();
        install(&addon("3.5.0"), Version(3, 5, 0), path, false).unwrap();
        assert_eq!(installed(path), Some(Version(3, 5, 0)));
        assert!(path.join("Viperium/GuildFire.blp").exists());
        assert!(!path.join("Viperium/Removed.lua").exists());
        let toc = "## Version: 3.6.0";
        for (bad, version) in [
            (addon("3.6.0"), Version(3, 7, 0)),
            (package(&[("Viperium/Viperium.toc", toc), ("Viperium/../../evil.lua", "")]), Version(3, 6, 0)),
            (package(&[("Viperium/Viperium.toc", toc), ("Altro/x.lua", "")]), Version(3, 6, 0)),
            (package(&[("Viperium/Viperium.toc", toc), ("Viperium/x.exe", "")]), Version(3, 6, 0)),
            (b"not a zip".to_vec(), Version(3, 6, 0)),
        ] {
            assert!(install(&bad, version, path, false).is_err());
            assert_eq!(installed(path), Some(Version(3, 5, 0)));
        }
        let names: Vec<_> = fs::read_dir(path).unwrap().map(|e| e.unwrap().file_name()).collect();
        assert_eq!(names, ["Viperium"]);
        uninstall(path).unwrap();
        uninstall(path).unwrap();
        assert_eq!(fs::read_dir(path).unwrap().count(), 0);
    }

    #[test]
    fn installs_two_folders_together_or_none() {
        let addons = tempfile::tempdir().unwrap();
        let path = addons.path();
        install(&addon("3.20.0"), Version(3, 20, 0), path, false).unwrap();
        assert!(install(&split_addon("3.21.0", "3.20.0"), Version(3, 21, 0), path, false).is_err());
        assert_eq!((installed(path), data_installed(path)), (Some(Version(3, 20, 0)), None));
        // What the app wrote moves into ViperiumDB and stays through the updates.
        fs::create_dir(path.join("Viperium_Dati")).unwrap();
        fs::write(path.join("Viperium_Dati/Dati.lua"), "ViperiumDesktop = {}").unwrap();
        for version in [Version(3, 21, 0), Version(3, 22, 0)] {
            install(&split_addon(&version.to_string(), &version.to_string()), version, path, false).unwrap();
            assert_eq!((installed(path), data_installed(path)), (Some(version), Some(version)));
            assert_eq!(fs::read_to_string(path.join("ViperiumDB/App.lua")).unwrap(), "ViperiumDesktop = {}");
        }
        let mut names: Vec<_> = fs::read_dir(path).unwrap().map(|e| e.unwrap().file_name()).collect();
        names.sort();
        assert_eq!(names, ["Viperium", "ViperiumDB"]);
        // An update that stopped between the two folders.
        fs::rename(path.join("ViperiumDB"), path.join("ViperiumDB.vecchio")).unwrap();
        assert!(install(b"broken", Version(3, 23, 0), path, false).is_err());
        assert_eq!(data_installed(path), Some(Version(3, 22, 0)));
        uninstall(path).unwrap();
        assert_eq!(fs::read_dir(path).unwrap().count(), 0);
    }

    #[test]
    fn keeps_the_old_pictures_until_the_game_closes() {
        let addons = tempfile::tempdir().unwrap();
        let path = addons.path();
        let version = |number: &str, picture: &str| {
            let toc = format!("## Version: {number}\nBase.lua\n");
            package(&[("Viperium/Viperium.toc", &toc), ("Viperium/Base.lua", number), (picture, number)])
        };
        let pictures = || {
            let mut names = pictures(&path.join("Viperium"));
            names.sort();
            names
        };
        install(&version("3.1.0", "Viperium/A.tga"), Version(3, 1, 0), path, false).unwrap();
        fs::write(path.join("Viperium/Old.lua"), "").unwrap();
        let known = listed(path);
        // Two updates in the same game: it still runs the first version.
        install(&version("3.2.0", "Viperium/A.blp"), Version(3, 2, 0), path, true).unwrap();
        assert!(!listed(path).is_subset(&known), "a new picture needs a new start of the game");
        install(&version("3.3.0", "Viperium/B.blp"), Version(3, 3, 0), path, true).unwrap();
        assert_eq!(pictures(), ["A.blp", "A.tga", "B.blp"]);
        assert_eq!(fs::read_to_string(path.join("Viperium/A.tga")).unwrap(), "3.1.0");
        assert!(!path.join("Viperium/Old.lua").exists());
        // A picture that comes back belongs to the new version.
        install(&version("3.4.0", "Viperium/A.tga"), Version(3, 4, 0), path, true).unwrap();
        let list = path.join("Viperium").join(KEPT);
        fs::write(&list, fs::read_to_string(&list).unwrap() + "\nBase.lua\n../x.tga").unwrap();
        fs::write(path.join("x.tga"), "").unwrap();
        tidy(path).unwrap();
        tidy(path).unwrap();
        assert_eq!(pictures(), ["A.tga"]);
        assert_eq!(fs::read_to_string(path.join("Viperium/A.tga")).unwrap(), "3.4.0");
        assert!(path.join("x.tga").exists() && path.join("Viperium/Base.lua").exists() && !list.exists());
        // With the game closed nothing stays.
        install(&version("3.5.0", "Viperium/B.blp"), Version(3, 5, 0), path, false).unwrap();
        assert_eq!(pictures(), ["B.blp"]);
        assert!(!list.exists());
    }

    #[test]
    fn two_copies_of_the_app_take_turns() {
        let addons = tempfile::tempdir().unwrap();
        let path = addons.path();
        install(&addon("3.4.1"), Version(3, 4, 1), path, false).unwrap();
        // The other copy is between the two renames.
        let turn = Turn::take(path).unwrap();
        fs::rename(path.join("Viperium"), path.join("Viperium.vecchio")).unwrap();
        fs::create_dir(path.join("Viperium.nuovo")).unwrap();
        for result in [install(&addon("3.5.0"), Version(3, 5, 0), path, false), uninstall(path), recover(path)] {
            assert!(result.unwrap_err().contains("Un'altra copia"));
        }
        assert!(path.join("Viperium.vecchio").exists() && path.join("Viperium.nuovo").exists());
        drop(turn);
        install(&addon("3.5.0"), Version(3, 5, 0), path, false).unwrap();
        let names: Vec<_> = fs::read_dir(path).unwrap().map(|e| e.unwrap().file_name()).collect();
        assert_eq!(names, ["Viperium"]);
    }

    #[test]
    fn recovers_an_interrupted_update_and_skips_a_development_copy() {
        let addons = tempfile::tempdir().unwrap();
        let path = addons.path();
        install(&addon("3.4.1"), Version(3, 4, 1), path, false).unwrap();
        fs::rename(path.join("Viperium"), path.join("Viperium.vecchio")).unwrap();
        assert!(install(b"broken", Version(3, 5, 0), path, false).is_err());
        assert_eq!(installed(path), Some(Version(3, 4, 1)));
        fs::create_dir(path.join("Viperium/.git")).unwrap();
        assert!(uninstall(path).is_err());
        assert!(install(&addon("3.5.0"), Version(3, 5, 0), path, false).is_err());
        assert_eq!(installed(path), Some(Version(3, 4, 1)));
    }
}
