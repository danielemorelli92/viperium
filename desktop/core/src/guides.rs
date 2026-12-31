//! The guides that the window shows. The package of the addon carries them in a
//! file that the game does not load, so they are as new as the addon and need no
//! new version of the app.

use std::fs::File;
use std::io::Read;
use std::path::Path;

const FILE: &str = "ViperiumDB/AppGuides.lua";
/// Changes when an older app could no longer draw the pages (`ui/guides.js`).
const FORMAT: u64 = 1;
const LARGEST: u64 = 16 * 1024 * 1024;

/// The guides of the installed addon, when this app can draw them.
pub fn installed(addons: &Path) -> Option<String> {
    let mut text = String::new();
    File::open(addons.join(FILE)).ok()?.take(LARGEST).read_to_string(&mut text).ok()?;
    // For the game the whole line is a comment.
    let guides = text.lines().find_map(|line| line.strip_prefix("--").filter(|rest| rest.starts_with('{')))?;
    let value: serde_json::Value = serde_json::from_str(guides).ok()?;
    let filled = |name: &str| value[name].as_array().is_some_and(|rows| !rows.is_empty());
    (value["format"] == FORMAT && filled("dungeons") && filled("classes")).then(|| guides.to_string())
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::fs;

    fn read(content: &str) -> Option<String> {
        let addons = tempfile::tempdir().unwrap();
        fs::create_dir(addons.path().join("ViperiumDB")).unwrap();
        fs::write(addons.path().join(FILE), content).unwrap();
        installed(addons.path())
    }

    #[test]
    fn reads_the_guides_of_the_addon() {
        let guides = r#"{"format":1,"dungeons":[{"name":"Maraudon"}],"classes":[{"name":"Druid"}]}"#;
        assert_eq!(read(&format!("-- A note.\n--{guides}\n")).as_deref(), Some(guides));
    }

    #[test]
    fn leaves_what_it_cannot_draw_to_the_guides_of_the_app() {
        assert_eq!(installed(tempfile::tempdir().unwrap().path()), None);
        for guides in [
            r#"{"format":2,"dungeons":[1],"classes":[1]}"#,
            r#"{"format":1,"dungeons":[],"classes":[1]}"#,
            r#"{"format":1,"dungeons":[1]}"#,
            r#"{"format":1,"dungeons":[1],"clas"#,
        ] {
            assert_eq!(read(&format!("--{guides}\n")), None, "{guides}");
        }
        assert_eq!(read(""), None);
    }

    /// The copy inside the app has the same format.
    #[test]
    fn draws_the_guides_of_the_app() {
        assert!(read(&format!("--{}", include_str!("../../ui/guides.json"))).is_some());
    }
}
