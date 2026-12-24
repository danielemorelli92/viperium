fn main() {
    println!("cargo:rerun-if-env-changed=VIPERIUM_UPDATE_PUBKEY");
    tauri_build::build();
}
