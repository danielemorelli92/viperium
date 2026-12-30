//! The features of the app, each in its own file. To remove one, delete its
//! file, its line in `all` and its card in `ui/index.html`.

use crate::engine::Feature;

pub mod account;
pub mod answers;
pub mod discord;
pub mod publish;
pub mod reminders;
pub mod updates;

/// The two features for officers, `publish` and `answers`, are hidden from
/// everybody for now (owner, 2026-12-24). To bring them back, make this `true`.
/// Their tests go on meanwhile.
const OFFICERS: bool = cfg!(test);

/// `server` is the Discord server given at build time, or empty.
pub fn all(server: &str) -> Vec<Box<dyn Feature>> {
    let mut features: Vec<Box<dyn Feature>> = vec![
        Box::new(updates::Updates::default()),
        Box::new(discord::Discord { server: server.to_string() }),
        // After the list, whose names it compares.
        Box::new(account::Account { server: server.to_string(), grant: None }),
        Box::new(reminders::Reminders),
    ];
    if OFFICERS {
        features.push(Box::new(publish::Publish));
        features.push(Box::new(answers::Answers));
    }
    features
}
