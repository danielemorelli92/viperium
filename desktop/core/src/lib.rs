//! Logic of the Viperium desktop companion. Everything here works on text and
//! folders given by the caller: the network, the secrets and the window live in
//! the `app` crate, behind the `engine::System` trait. The companion only reads and writes addon files; it never
//! touches the game process, its memory, its network or the input devices.

pub mod account;
pub mod callback;
pub mod engine;
pub mod events;
pub mod features;
pub mod feed;
pub mod guides;
pub mod links;
pub mod lua;
pub mod names;
pub mod presence;
pub mod release;
pub mod reminders;
pub mod wow;

pub type Result<T> = std::result::Result<T, String>;

pub(crate) fn io(action: &str, error: std::io::Error) -> String {
    format!("{action}: {error}")
}
