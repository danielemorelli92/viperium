//! The access with Discord: opens its page in the browser and waits for the
//! answer on an address of this PC.

use crate::{ask, Shared};
use std::net::{Ipv4Addr, TcpListener};
use std::sync::atomic::Ordering;
use tauri::{AppHandle, Manager};
use viperium_desktop_core::account::{Attempt, Callback, PORTS};
use viperium_desktop_core::callback::{wait, PAUSE};
use viperium_desktop_core::engine::Command;
use viperium_desktop_core::Result;

/// Starts an access; one still waiting ends. The answer comes later.
pub fn start(app: &AppHandle, shared: &Shared) -> Result<()> {
    let turn = shared.attempt.fetch_add(1, Ordering::SeqCst) + 1;
    let listener = listen()?;
    let port = listener.local_addr().map_err(|e| e.to_string())?.port();
    let attempt = Attempt::new(port)?;
    crate::system::browse(&attempt.address())?;
    ask(shared, Command::Waiting(true))?;
    let app = app.clone();
    std::thread::spawn(move || {
        let shared = app.state::<Shared>();
        let found = wait(&listener, &attempt, || shared.attempt.load(Ordering::SeqCst) == turn);
        // Free for the next access before the exchange with Discord.
        drop(listener);
        if shared.attempt.load(Ordering::SeqCst) != turn {
            return;
        }
        match found {
            Some(Callback::Accepted(grant)) => {
                if let Err(error) = ask(&shared, Command::SignIn(grant)) {
                    crate::system::notify(&app, "Accesso a Discord", &error);
                }
                crate::show(&app);
            }
            _ => {
                let _ = ask(&shared, Command::Waiting(false));
            }
        }
    });
    Ok(())
}

pub fn cancel(shared: &Shared) -> Result<()> {
    shared.attempt.fetch_add(1, Ordering::SeqCst);
    ask(shared, Command::Waiting(false))
}

/// Only this PC can reach the address. An access just cancelled holds its port
/// for one more pause.
fn listen() -> Result<TcpListener> {
    for _ in 0..5 {
        for port in PORTS {
            if let Ok(listener) = TcpListener::bind((Ipv4Addr::LOCALHOST, port)) {
                listener.set_nonblocking(true).map_err(|e| e.to_string())?;
                return Ok(listener);
            }
        }
        std::thread::sleep(PAUSE);
    }
    Err("Un altro programma occupa le porte dell'accesso: riavvia il PC e riprova".into())
}
