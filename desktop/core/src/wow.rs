//! Where the Forever client keeps its files.

use crate::{io, Result};
use std::collections::VecDeque;
use std::fs;
use std::path::{Path, PathBuf};

const CLIENT: &str = "_forever_";
/// How deep and how long to look for the game, such as in D:\\Giochi\\Blizzard\\World of Warcraft.
const DEEPEST: usize = 3;
const MOST_FOLDERS: usize = 20_000;

/// The `_forever_` folder of an installation.
#[derive(Clone, Debug, PartialEq)]
pub struct Client {
    pub root: PathBuf,
}

impl Client {
    /// Accepts the World of Warcraft folder or the client folder itself.
    pub fn open(path: &Path) -> Option<Client> {
        let inner = path.join(CLIENT);
        let named = path
            .file_name()
            .is_some_and(|name| name.to_string_lossy().eq_ignore_ascii_case(CLIENT));
        if named && path.is_dir() {
            Some(Client { root: path.to_path_buf() })
        } else if inner.is_dir() {
            Some(Client { root: inner })
        } else {
            None
        }
    }

    /// The client in a folder that the user points to: the one of the game, one
    /// inside it, or one that holds it, such as a whole disk.
    pub fn near(path: &Path) -> Option<Client> {
        path.ancestors().take(4).find_map(Client::open).or_else(|| Client::search(vec![path.to_path_buf()]))
    }

    /// Looks into the folders, the nearest ones first.
    fn search(from: Vec<PathBuf>) -> Option<Client> {
        let mut waiting: VecDeque<(PathBuf, usize)> = from.into_iter().map(|path| (path, 0)).collect();
        for _ in 0..MOST_FOLDERS {
            let (path, depth) = waiting.pop_front()?;
            if let Some(client) = Client::open(&path) {
                return Some(client);
            }
            let Some(entries) = (depth < DEEPEST).then(|| fs::read_dir(&path).ok()).flatten() else {
                continue;
            };
            // Links are not folders here, so the search cannot turn in circles.
            for entry in entries.flatten().filter(|entry| entry.file_type().is_ok_and(|kind| kind.is_dir())) {
                let name = entry.file_name().to_string_lossy().to_lowercase();
                if !name.starts_with('$') && name != "windows" {
                    waiting.push_back((entry.path(), depth + 1));
                }
            }
        }
        None
    }

    /// The first installation among the folders given, the usual places and then
    /// every disk.
    pub fn find(hints: &[PathBuf]) -> Option<Client> {
        // The game registers the folder of one client: the others are beside it.
        let known = hints.iter().find_map(|hint| hint.ancestors().take(3).find_map(Client::open));
        if known.is_some() {
            return known;
        }
        let places = ["Program Files (x86)", "Program Files", "Games", "Giochi", "Blizzard", ""];
        let usual = ('C'..='Z').find_map(|drive| {
            places.iter().find_map(|place| {
                let mut path = PathBuf::from(format!("{drive}:\\"));
                if !place.is_empty() {
                    path.push(place);
                }
                Client::open(&path.join("World of Warcraft"))
            })
        });
        usual.or_else(|| Client::search(('C'..='Z').map(|drive| PathBuf::from(format!("{drive}:\\"))).collect()))
    }

    pub fn addons(&self) -> PathBuf {
        self.root.join("Interface").join("AddOns")
    }

    /// The SavedVariables file of Viperium for each game account.
    pub fn saved_variables(&self) -> Result<Vec<(String, PathBuf)>> {
        let accounts = self.root.join("WTF").join("Account");
        if !accounts.is_dir() {
            return Ok(Vec::new());
        }
        let mut files = Vec::new();
        for entry in fs::read_dir(&accounts).map_err(|e| io("Cartella degli account", e))? {
            let entry = entry.map_err(|e| io("Cartella degli account", e))?;
            let file = entry.path().join("SavedVariables").join("Viperium.lua");
            if file.is_file() {
                files.push((entry.file_name().to_string_lossy().into_owned(), file));
            }
        }
        files.sort();
        Ok(files)
    }

    /// Deletes the saved data of Viperium in every account. Other addons keep
    /// theirs.
    pub fn delete_saved(&self) -> Result<()> {
        for (_, file) in self.saved_variables()? {
            fs::remove_file(&file).map_err(|e| io("Dati salvati", e))?;
            // The copy that the game itself keeps of the previous save.
            let _ = fs::remove_file(file.with_extension("lua.bak"));
        }
        Ok(())
    }

    /// Names of the game programs in the client folder, in lower case.
    pub fn programs(&self) -> Vec<String> {
        let Ok(entries) = fs::read_dir(&self.root) else {
            return Vec::new();
        };
        entries
            .flatten()
            .map(|entry| entry.file_name().to_string_lossy().to_lowercase())
            .filter(|name| name.starts_with("wow") && name.ends_with(".exe"))
            .collect()
    }

    /// Whether a list of running program names includes the game. Without a
    /// known program every `wow*.exe` counts, so an unknown client is never
    /// changed while it runs.
    pub fn runs_in(&self, running: &[String]) -> bool {
        let programs = self.programs();
        running.iter().map(|name| name.to_lowercase()).any(|name| {
            if programs.is_empty() {
                name.starts_with("wow") && name.ends_with(".exe")
            } else {
                programs.contains(&name)
            }
        })
    }
}

/// Program names from `tasklist /fo csv /nh`.
pub fn task_names(output: &str) -> Vec<String> {
    output
        .lines()
        .filter_map(|line| line.trim().strip_prefix('"')?.split('"').next())
        .map(str::to_string)
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn finds_the_client_its_accounts_and_the_running_game() {
        let root = tempfile::tempdir().unwrap();
        assert_eq!(Client::open(root.path()), None);
        let forever = root.path().join("_forever_");
        let saved = forever.join("WTF/Account/123#1/SavedVariables");
        fs::create_dir_all(&saved).unwrap();
        fs::create_dir_all(forever.join("WTF/Account/SavedVariables")).unwrap();
        fs::write(saved.join("Viperium.lua"), "").unwrap();
        let client = Client::open(root.path()).unwrap();
        assert_eq!(Client::open(&forever), Some(client.clone()));
        let retail = root.path().join("_retail_");
        assert_eq!(Client::find(&[retail]), Some(client.clone()));
        // A disk with the game some folders down, and a folder inside the game.
        let disk = tempfile::tempdir().unwrap();
        let deep = disk.path().join("Giochi/Blizzard/World of Warcraft/_forever_");
        fs::create_dir_all(deep.join("Interface")).unwrap();
        fs::create_dir_all(disk.path().join("Foto/2026")).unwrap();
        assert_eq!(Client::near(disk.path()), Some(Client { root: deep.clone() }));
        assert_eq!(Client::near(&deep.join("Interface")), Some(Client { root: deep }));
        assert_eq!(Client::near(&disk.path().join("Foto")), None);
        let files = client.saved_variables().unwrap();
        assert_eq!(files.len(), 1);
        assert_eq!(files[0].0, "123#1");

        let running = task_names("\"System\",\"4\"\r\n\"WowForever.exe\",\"99\",\"Console\"\r\n\r\n");
        assert_eq!(running, ["System", "WowForever.exe"]);
        assert!(client.runs_in(&running));
        fs::write(forever.join("WowForever.exe"), "").unwrap();
        assert!(client.runs_in(&running));
        fs::write(saved.join("Altro.lua"), "").unwrap();
        fs::write(saved.join("Viperium.lua.bak"), "").unwrap();
        client.delete_saved().unwrap();
        assert_eq!(fs::read_dir(&saved).unwrap().count(), 1);
        assert!(!client.runs_in(&["WowClassic.exe".into(), "explorer.exe".into()]));
    }
}
