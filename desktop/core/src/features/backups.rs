//! Copies the saved data of the addon each time the game writes it.

use crate::engine::{Context, Feature, Outcome};
use crate::{backup, Result};
use std::collections::BTreeMap;
use std::fs;
use std::path::PathBuf;
use std::time::SystemTime;

#[derive(Default)]
pub struct Backups {
    seen: BTreeMap<PathBuf, SystemTime>,
}

impl Feature for Backups {
    fn name(&self) -> &'static str {
        "backups"
    }

    fn starts_on(&self) -> bool {
        true
    }

    fn run(&mut self, context: &mut Context) -> Result<Outcome> {
        let mut count = 0;
        for (account, file) in context.client.saved_variables()? {
            let time = fs::metadata(&file).and_then(|m| m.modified()).ok();
            if time.is_none() || self.seen.get(&file) != time.as_ref() {
                backup::save(&context.copies(), &account, &file, context.now)?;
                self.seen.extend(time.map(|time| (file, time)));
            }
            count += backup::list(&context.copies(), &account)?.len();
        }
        let text = match count {
            0 => "Nessuna copia ancora: la prima arriva quando esci dal gioco".into(),
            1 => "1 copia al sicuro".into(),
            _ => format!("{count} copie al sicuro"),
        };
        Ok(Outcome { text, again: 60 })
    }
}
