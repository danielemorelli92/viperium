//! Copies of the addon data, so a lost or damaged file can be brought back.

use crate::{feed, io, Result};
use serde::Serialize;
use std::collections::BTreeSet;
use std::fs;
use std::path::{Path, PathBuf};

const RECENT: usize = 5;
const DAYS: usize = 14;

#[derive(Clone, Debug, PartialEq, Serialize)]
pub struct Copy {
    pub account: String,
    pub at: u64,
    pub size: u64,
}

fn name(at: u64) -> String {
    format!("{at}.lua")
}

fn account_folder(store: &Path, account: &str) -> Result<PathBuf> {
    let odd = account.is_empty() || account.starts_with('.') || account.contains(['/', '\\', ':']);
    if odd {
        return Err("Nome dell'account non valido".into());
    }
    Ok(store.join(account))
}

/// The copies of one account, newest first.
pub fn list(store: &Path, account: &str) -> Result<Vec<Copy>> {
    let folder = account_folder(store, account)?;
    let Ok(entries) = fs::read_dir(&folder) else {
        return Ok(Vec::new());
    };
    let mut copies: Vec<Copy> = entries
        .flatten()
        .filter_map(|entry| {
            let at = entry.file_name().to_str()?.strip_suffix(".lua")?.parse().ok()?;
            Some(Copy { account: account.to_string(), at, size: entry.metadata().ok()?.len() })
        })
        .collect();
    copies.sort_by_key(|copy| std::cmp::Reverse(copy.at));
    Ok(copies)
}

/// Copies the file unless the newest copy is identical. Returns whether a copy
/// was made.
pub fn save(store: &Path, account: &str, file: &Path, now: u64) -> Result<bool> {
    let content = fs::read(file).map_err(|e| io("Dati dell'addon", e))?;
    // The game leaves an empty file when it is closed abruptly.
    if content.iter().all(u8::is_ascii_whitespace) || content.contains(&0) {
        return Ok(false);
    }
    let folder = account_folder(store, account)?;
    let copies = list(store, account)?;
    if let Some(last) = copies.first() {
        if fs::read(folder.join(name(last.at))).ok().as_deref() == Some(&content) {
            return Ok(false);
        }
    }
    fs::create_dir_all(&folder).map_err(|e| io("Cartella delle copie", e))?;
    feed::replace(&folder.join(name(now)), &content)?;
    prune(store, account)?;
    Ok(true)
}

/// Keeps the last five copies and the newest of each of the last fourteen days
/// with a copy, so many reloads in one evening cannot push out older days.
fn prune(store: &Path, account: &str) -> Result<()> {
    let folder = account_folder(store, account)?;
    let mut days = BTreeSet::new();
    for (index, copy) in list(store, account)?.iter().enumerate() {
        let first_of_day = days.len() < DAYS && days.insert(copy.at / 86_400);
        if index >= RECENT && !first_of_day {
            fs::remove_file(folder.join(name(copy.at))).map_err(|e| io("Copie vecchie", e))?;
        }
    }
    Ok(())
}

/// Puts a copy back in place of the current file, which is copied first.
/// The caller makes sure that the game is closed.
pub fn restore(store: &Path, account: &str, at: u64, file: &Path, now: u64) -> Result<()> {
    let content = fs::read(account_folder(store, account)?.join(name(at)))
        .map_err(|e| io("Copia non trovata", e))?;
    if file.exists() {
        save(store, account, file, now)?;
    }
    feed::replace(file, &content)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn copies_changes_only_and_restores_without_losing_the_current_file() {
        let root = tempfile::tempdir().unwrap();
        let (store, file) = (root.path().join("copie"), root.path().join("Viperium.lua"));
        fs::write(&file, "A = 1").unwrap();
        assert!(save(&store, "ACC", &file, 100).unwrap());
        assert!(!save(&store, "ACC", &file, 200).unwrap());
        for broken in ["", "\0\0\0"] {
            fs::write(&file, broken).unwrap();
            assert!(!save(&store, "ACC", &file, 250).unwrap());
        }
        fs::write(&file, "A = 2").unwrap();
        restore(&store, "ACC", 100, &file, 300).unwrap();
        assert_eq!(fs::read_to_string(&file).unwrap(), "A = 1");
        let kept: Vec<_> = list(&store, "ACC").unwrap().iter().map(|c| c.at).collect();
        assert_eq!(kept, [300, 100]);
        assert!(restore(&store, "ACC", 5, &file, 400).is_err());
        assert!(save(&store, "..", &file, 400).is_err());
        assert!(save(&store, "a/b", &file, 400).is_err());
    }

    #[test]
    fn many_reloads_keep_the_previous_days() {
        let root = tempfile::tempdir().unwrap();
        let (store, file) = (root.path().join("copie"), root.path().join("Viperium.lua"));
        for (index, at) in (0..20u64)
            .map(|day| day * 86_400)
            .chain((0..30).map(|i| 20 * 86_400 + i * 60))
            .enumerate()
        {
            fs::write(&file, format!("A = {index}")).unwrap();
            save(&store, "ACC", &file, at).unwrap();
        }
        let kept: Vec<_> = list(&store, "ACC").unwrap().iter().map(|c| c.at / 86_400).collect();
        assert_eq!(kept.len(), RECENT + DAYS - 1);
        assert_eq!(kept.last(), Some(&7));
    }
}
