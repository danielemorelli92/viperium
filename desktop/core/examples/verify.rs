//! Checks files with the key and the code that the app uses, before a release:
//! the signature of each one, and that the packages of the addon install.
//! `VIPERIUM_UPDATE_PUBKEY=... cargo run --example verify -- FILE...`, with
//! each signature in `FILE.sig`.

use std::path::Path;
use viperium_desktop_core::release::{install, verify, Version};

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let key = std::env::var("VIPERIUM_UPDATE_PUBKEY")?;
    for file in std::env::args().skip(1) {
        let content = std::fs::read(&file)?;
        verify(&content, &std::fs::read_to_string(format!("{file}.sig"))?, &key)?;
        println!("signature verified: {file}");
        let name = Path::new(&file).file_name().unwrap_or_default().to_string_lossy();
        if let Some(version) = name.strip_prefix("Viperium-").and_then(|name| name.strip_suffix(".zip")) {
            let version = version.strip_suffix("-split").unwrap_or(version);
            let addons = tempfile::tempdir()?;
            install(&content, Version::parse(version).ok_or("a package without a version")?, addons.path(), false)?;
            println!("installs: {file}");
        }
    }
    Ok(())
}
