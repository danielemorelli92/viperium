//! The notice over the game: a small window above the others that takes neither
//! the focus nor the clicks, except on its X, and goes away alone. It is a window
//! of the app, as any other: nothing is drawn inside the game.

use std::sync::atomic::{AtomicBool, Ordering};
use std::time::{Duration, Instant};
use tauri::{AppHandle, Manager, WebviewUrl, WebviewWindow, WebviewWindowBuilder};

const LABEL: &str = "banner";
const WIDTH: f64 = 330.0;
const HEIGHT: f64 = 25.0;
/// Enough to read one line twice, also while fighting.
const SHOWN: Duration = Duration::from_secs(8);
/// Its middle, in parts of the width of the game: between the corner of the
/// character and the buffs, which may reach the centre.
#[cfg(windows)]
const MIDDLE: f64 = 0.4;
/// The side of the square at the right end that closes it, as in `ui/banner.css`.
#[cfg(windows)]
const CLOSE: f64 = 30.0;
/// Shorter than any click.
#[cfg(windows)]
const LOOK: Duration = Duration::from_millis(15);
static SHOWING: AtomicBool = AtomicBool::new(false);

/// Whether the app must stay open: an update of the app would take the notice
/// away halfway, and it would not come back.
pub fn showing() -> bool {
    SHOWING.load(Ordering::Relaxed)
}

pub fn show(app: &AppHandle, version: &str, restart: bool) {
    // Taken now: in a moment the player may have gone to another window.
    let Some(game) = front() else { return };
    SHOWING.store(true, Ordering::Relaxed);
    let app = app.clone();
    // Digits and points only: nothing to escape.
    let page = format!("banner.html?{version}{}", if restart { "&restart" } else { "" });
    std::thread::spawn(move || {
        stay(&app, &page, &game);
        SHOWING.store(false, Ordering::Relaxed);
    });
}

fn stay(app: &AppHandle, page: &str, game: &Area) {
    if let Some(last) = app.get_webview_window(LABEL) {
        let _ = last.destroy();
    }
    let window = WebviewWindowBuilder::new(app, LABEL, WebviewUrl::App(page.into()))
        .title("Viperium: nuova versione")
        .inner_size(WIDTH, HEIGHT)
        // Or `appear` could not make it lower than a title bar.
        .min_inner_size(WIDTH, HEIGHT)
        .decorations(false)
        .resizable(false)
        .skip_taskbar(true)
        .always_on_top(true)
        .focused(false)
        .focusable(false)
        .visible(false)
        // The page draws the corners of the addon.
        .transparent(true)
        .shadow(false)
        .build();
    let Ok(window) = window else { return };
    let _ = window.set_ignore_cursor_events(true);
    if appear(&window, game).is_some() {
        wait(&window, Instant::now() + SHOWN);
    }
    let _ = window.destroy();
}

/// Left, top and right of the window of the game.
struct Area(i32, i32, i32);

#[cfg(windows)]
fn front() -> Option<Area> {
    use windows::Win32::Foundation::RECT;
    use windows::Win32::UI::WindowsAndMessaging::{GetForegroundWindow, GetWindowRect};
    let mut area = RECT::default();
    unsafe { GetWindowRect(GetForegroundWindow(), &mut area) }.ok()?;
    Some(Area(area.left, area.top, area.right))
}

#[cfg(not(windows))]
fn front() -> Option<Area> {
    None
}

/// Hanging from the upper edge of the game. The `show` of Tauri would give it
/// the focus, whatever the window was made with.
#[cfg(windows)]
fn appear(window: &WebviewWindow, game: &Area) -> Option<()> {
    use windows::Win32::UI::WindowsAndMessaging::{SetWindowPos, HWND_TOPMOST, SWP_NOACTIVATE, SWP_SHOWWINDOW};
    let handle = window.hwnd().ok()?;
    let Area(left, top, right) = *game;
    let middle = left + (f64::from(right - left) * MIDDLE) as i32;
    // Twice: on a screen with another scale the first move changes its size. The
    // size is given here because Windows makes every new window as high as a title bar.
    for flags in [SWP_NOACTIVATE, SWP_NOACTIVATE | SWP_SHOWWINDOW] {
        let scale = window.scale_factor().ok()?;
        let (width, height) = ((WIDTH * scale).round() as i32, (HEIGHT * scale).round() as i32);
        unsafe { SetWindowPos(handle, Some(HWND_TOPMOST), middle - width / 2, top, width, height, flags) }.ok()?;
    }
    Some(())
}

/// Until the end, or a click on the X. Only there the window stops letting the
/// mouse through. The page would take the focus with the click, so it gets none:
/// its window is disabled and the buttons are read here.
#[cfg(windows)]
fn wait(window: &WebviewWindow, end: Instant) {
    use windows::Win32::Foundation::{POINT, RECT};
    use windows::Win32::UI::Input::KeyboardAndMouse::{EnableWindow, GetAsyncKeyState, VK_LBUTTON, VK_MBUTTON, VK_RBUTTON, VK_XBUTTON1, VK_XBUTTON2};
    use windows::Win32::UI::WindowsAndMessaging::{
        GetCursorPos, GetWindow, GetWindowLongPtrW, GetWindowRect, SetWindowLongPtrW, GWL_EXSTYLE, GW_CHILD, WS_EX_TRANSPARENT,
    };
    let (Ok(handle), Ok(scale)) = (window.hwnd(), window.scale_factor()) else { return };
    let side = (CLOSE * scale) as i32;
    // Any button: one held in the game must be let go there. Not only the sign:
    // a touch may be shorter than a look. All are read, to forget the old ones.
    let down = || {
        let buttons = [VK_LBUTTON, VK_RBUTTON, VK_MBUTTON, VK_XBUTTON1, VK_XBUTTON2];
        buttons.into_iter().filter(|button| unsafe { GetAsyncKeyState(i32::from(button.0)) } != 0).count() > 0
    };
    if let Ok(page) = unsafe { GetWindow(handle, GW_CHILD) } {
        let _ = unsafe { EnableWindow(page, false) };
    }
    let (mut ready, mut pressed) = (false, false);
    while Instant::now() < end || pressed {
        std::thread::sleep(LOOK);
        let (mut spot, mut area) = (POINT::default(), RECT::default());
        if unsafe { GetCursorPos(&mut spot).is_err() || GetWindowRect(handle, &mut area).is_err() } {
            return;
        }
        let over = (area.right - side..area.right).contains(&spot.x) && (area.top..area.bottom).contains(&spot.y);
        let held = down();
        if pressed {
            // The release stays here too, not in the game.
            if !held {
                return;
            }
        } else if held {
            // One that began elsewhere, such as turning the view, is of the game.
            pressed = ready && over;
        } else if over != ready {
            ready = over;
            unsafe {
                let style = GetWindowLongPtrW(handle, GWL_EXSTYLE);
                let through = WS_EX_TRANSPARENT.0 as isize;
                SetWindowLongPtrW(handle, GWL_EXSTYLE, if over { style & !through } else { style | through });
            }
            let _ = window.eval(format!("document.body.classList.toggle('close', {over})"));
        }
    }
}

#[cfg(not(windows))]
fn wait(_: &WebviewWindow, _: Instant) {}

#[cfg(not(windows))]
fn appear(_: &WebviewWindow, _: &Area) -> Option<()> {
    None
}
