fn main() {
    println!("cargo:rerun-if-env-changed=VIPERIUM_UPDATE_PUBKEY");
    println!("cargo:rerun-if-env-changed=VIPERIUM_DISCORD_SERVER");
    let server = std::env::var("VIPERIUM_DISCORD_SERVER").unwrap_or_default();
    let valid = (17..=20).contains(&server.len()) && server.bytes().all(|b| b.is_ascii_digit());
    // The value stays out of the message: the build log is public.
    assert!(server.is_empty() || valid, "VIPERIUM_DISCORD_SERVER is not a server ID");
    tauri_build::build();
}
