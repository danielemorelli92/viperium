//! Checks files with the key and the code that the app uses, before a release.
//! `VIPERIUM_UPDATE_PUBKEY=... cargo run --example verify -- FILE...`, with
//! each signature in `FILE.sig`.

use viperium_desktop_core::release::verify;

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let key = std::env::var("VIPERIUM_UPDATE_PUBKEY")?;
    for file in std::env::args().skip(1) {
        verify(&std::fs::read(&file)?, &std::fs::read_to_string(format!("{file}.sig"))?, &key)?;
        println!("signature verified: {file}");
    }
    Ok(())
}
