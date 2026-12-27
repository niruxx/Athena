//! The service layer between the Qt frontend and `athena-core`: requests
//! come in as a method name with JSON arguments, answers go back as JSON.
//!
//! Commands never cross this boundary. A request that would change the
//! system returns a token for a plan kept here ([`plans`]), and
//! [`athena_run`] runs the plan behind a token.

mod args;
mod details;
mod packages;
mod plans;
mod runner;
mod service;
mod sources;
mod tools;
mod transactions;

use std::ffi::{CStr, CString, c_char, c_int, c_void};
use std::panic::{AssertUnwindSafe, catch_unwind};

pub use service::call;

/// # Safety
/// `text` is null or a NUL-terminated string.
unsafe fn string(text: *const c_char) -> String {
    if text.is_null() {
        return String::new();
    }
    unsafe { CStr::from_ptr(text) }.to_string_lossy().into_owned()
}

fn owned(text: String) -> *mut c_char {
    CString::new(text.replace('\0', "")).unwrap_or_default().into_raw()
}

/// Answers `{"ok": …}` or `{"error": "…"}`. Blocks; call it off the GUI
/// thread. Free the result with [`athena_free`].
///
/// # Safety
/// Both arguments are NUL-terminated strings.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn athena_call(method: *const c_char, args: *const c_char) -> *mut c_char {
    let (method, args) = unsafe { (string(method), string(args)) };
    let answer = catch_unwind(AssertUnwindSafe(|| {
        let args = serde_json::from_str(&args).unwrap_or_default();
        match call(&method, &args) {
            Ok(value) => serde_json::json!({ "ok": value }),
            // Tools can fail without a word. An empty error would read as success.
            Err(error) if error.trim().is_empty() => serde_json::json!({ "error": "The command failed without saying why." }),
            Err(error) => serde_json::json!({ "error": error }),
        }
    }))
    .unwrap_or_else(|_| serde_json::json!({ "error": format!("Internal error in “{method}”") }));
    owned(answer.to_string())
}

/// # Safety
/// `text` came from [`athena_call`] and wasn't freed before.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn athena_free(text: *mut c_char) {
    if !text.is_null() {
        drop(unsafe { CString::from_raw(text) });
    }
}

struct Listener(extern "C" fn(*mut c_void, *const c_char), *mut c_void);
// The caller promises its callback may be called from any thread.
unsafe impl Send for Listener {}
unsafe impl Sync for Listener {}

/// Runs a plan and blocks until it ends, reporting events as JSON from
/// several threads.
///
/// # Safety
/// `args` is a NUL-terminated string; `listener` is thread-safe and `user`
/// stays valid until this returns.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn athena_run(args: *const c_char, listener: extern "C" fn(*mut c_void, *const c_char), user: *mut c_void) {
    let args = serde_json::from_str(&unsafe { string(args) }).unwrap_or_default();
    let listener = Listener(listener, user);
    runner::run(&args, &move |event| {
        let listener = &listener;
        let text = CString::new(event.to_string().replace('\0', "")).unwrap_or_default();
        (listener.0)(listener.1, text.as_ptr());
    });
}

/// Skips the commands after the one now running. The running one finishes:
/// interrupting a package manager can leave the system half-changed.
#[unsafe(no_mangle)]
pub extern "C" fn athena_stop_after_step() {
    runner::stop_after_step();
}

/// The `--execute-reviewed-aur` entry point; returns the exit code.
///
/// # Safety
/// `path` is a NUL-terminated string.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn athena_execute_reviewed_aur(path: *const c_char) -> c_int {
    match athena_core::aur::execute_manifest(std::path::Path::new(&unsafe { string(path) })) {
        Ok(()) => 0,
        Err(error) => {
            eprintln!("AUR build stopped: {error}");
            1
        }
    }
}
