//! The access with Discord: opens its page in the browser and waits for the
//! answer on an address of this PC.

use crate::{ask, store, Shared};
use std::io::{ErrorKind, Read, Write};
use std::net::{Ipv4Addr, TcpListener, TcpStream};
use std::sync::atomic::Ordering;
use std::time::{Duration, Instant};
use tauri::{AppHandle, Manager};
use viperium_desktop_core::account::{Attempt, Callback, PORTS};
use viperium_desktop_core::engine::Command;
use viperium_desktop_core::Result;

/// Who does not answer the page of Discord finds the button again.
const PATIENCE: Duration = Duration::from_secs(300);
const PAUSE: Duration = Duration::from_millis(200);
const LONGEST: usize = 4096;

/// Starts an access; one still waiting ends. The answer comes later.
pub fn start(app: &AppHandle, shared: &Shared) -> Result<()> {
    let turn = shared.attempt.fetch_add(1, Ordering::SeqCst) + 1;
    let listener = listen()?;
    let port = listener.local_addr().map_err(|e| e.to_string())?.port();
    let attempt = Attempt::new(port)?;
    store::open(&attempt.address())?;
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

/// The answer to this attempt, or `None` when the time is over or the user gave up.
fn wait(listener: &TcpListener, attempt: &Attempt, wanted: impl Fn() -> bool) -> Option<Callback> {
    let start = Instant::now();
    while wanted() && start.elapsed() < PATIENCE {
        match listener.accept() {
            Ok((stream, _)) => match answer(stream, attempt) {
                Callback::Other => {}
                found => return Some(found),
            },
            Err(error) if error.kind() == ErrorKind::WouldBlock => std::thread::sleep(PAUSE),
            Err(_) => return None,
        }
    }
    None
}

/// Reads the first line of a request and writes a page for the browser.
fn answer(mut stream: TcpStream, attempt: &Attempt) -> Callback {
    let limit = Some(Duration::from_secs(2));
    // On Windows the connection does not wait, like its listener.
    if stream.set_nonblocking(false).is_err() || stream.set_read_timeout(limit).is_err() || stream.set_write_timeout(limit).is_err() {
        return Callback::Other;
    }
    let mut text = Vec::new();
    let mut part = [0; 1024];
    // The whole head: closing with something unread would cut the answer.
    while text.len() < LONGEST && !text.windows(4).any(|end| end == b"\r\n\r\n") {
        match stream.read(&mut part) {
            Ok(count @ 1..) => text.extend_from_slice(&part[..count]),
            _ => break,
        }
    }
    let text = String::from_utf8_lossy(&text);
    let found = text.split_once("\r\n").map_or(Callback::Other, |(line, _)| attempt.callback(line));
    let (status, words) = match found {
        Callback::Accepted(_) => ("200 OK", "Fatto. Puoi chiudere questa pagina e tornare a Viperium."),
        Callback::Refused => ("200 OK", "Accesso annullato. Puoi chiudere questa pagina."),
        Callback::Other => ("404 Not Found", "Questa pagina non esiste."),
    };
    let page = format!("<!doctype html><html lang=\"it\"><meta charset=\"utf-8\"><title>Viperium</title><body style=\"background:#141b18;color:#f4eedc;font:20px sans-serif;text-align:center;padding-top:20vh\"><p>{words}</p></body></html>");
    let _ = write!(
        stream,
        "HTTP/1.1 {status}\r\nContent-Type: text/html; charset=utf-8\r\nContent-Length: {}\r\nCache-Control: no-store\r\nReferrer-Policy: no-referrer\r\nConnection: close\r\n\r\n{page}",
        page.len()
    );
    found
}

#[cfg(test)]
mod tests {
    use super::*;

    fn get(port: u16, target: &str) -> String {
        let mut stream = TcpStream::connect((Ipv4Addr::LOCALHOST, port)).unwrap();
        write!(stream, "GET {target} HTTP/1.1\r\nHost: 127.0.0.1\r\n\r\n").unwrap();
        let mut text = String::new();
        stream.read_to_string(&mut text).unwrap();
        text
    }

    #[test]
    fn waits_for_the_answer_of_this_attempt() {
        let listener = TcpListener::bind((Ipv4Addr::LOCALHOST, 0)).unwrap();
        listener.set_nonblocking(true).unwrap();
        let port = listener.local_addr().unwrap().port();
        let attempt = Attempt::new(port).unwrap();
        let address = attempt.address();
        let state = address.split("state=").nth(1).unwrap().split('&').next().unwrap().to_string();
        let browser = std::thread::spawn(move || {
            assert!(get(port, "/favicon.ico").starts_with("HTTP/1.1 404"));
            assert!(get(port, "/discord?code=falso&state=altro").starts_with("HTTP/1.1 404"));
            assert!(get(port, &format!("/discord?code=vero&state={state}")).contains("Fatto."));
        });
        let Some(Callback::Accepted(grant)) = wait(&listener, &attempt, || true) else { panic!("no answer") };
        assert_eq!(grant.code, "vero");
        browser.join().unwrap();
        assert_eq!(wait(&listener, &attempt, || false), None);
    }
}
