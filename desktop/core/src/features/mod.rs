//! The features of the app, each in its own file. To remove one, delete its
//! file, its line in `all` and its card in `ui/index.html`.

use crate::engine::Feature;

pub mod answers;
pub mod backups;
pub mod discord;
pub mod publish;
pub mod reminders;
pub mod updates;

/// `server` is the Discord server given at build time, or empty.
pub fn all(server: &str) -> Vec<Box<dyn Feature>> {
    vec![
        Box::new(updates::Updates::default()),
        Box::new(discord::Discord { server: server.to_string() }),
        Box::new(backups::Backups::default()),
        Box::new(publish::Publish),
        Box::new(answers::Answers),
        Box::new(reminders::Reminders),
    ]
}
