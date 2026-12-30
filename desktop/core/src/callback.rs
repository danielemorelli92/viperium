//! The address of this PC where the browser brings the answer of Discord. The
//! caller opens it, on 127.0.0.1 only, and closes it right after.

use crate::account::{Attempt, Callback};
use std::io::{ErrorKind, Read, Write};
use std::net::{TcpListener, TcpStream};
use std::time::{Duration, Instant};

/// Who does not answer the page of Discord finds the button again.
const PATIENCE: Duration = Duration::from_secs(300);
pub const PAUSE: Duration = Duration::from_millis(200);
const LONGEST: usize = 4096;

/// The answer to this attempt, or `None` when the time is over or the user gave up.
pub fn wait(listener: &TcpListener, attempt: &Attempt, wanted: impl Fn() -> bool) -> Option<Callback> {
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
    use std::net::Ipv4Addr;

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
