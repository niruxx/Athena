//! What a token stands for.
use std::collections::HashMap;
use std::path::PathBuf;
use std::sync::{LazyLock, Mutex};

use athena_core::{Command, aur, backup, cleanup};

#[derive(Clone)]
pub enum Plan {
    Commands(Vec<Command>),
    /// Files to delete, as listed for the user.
    Files(cleanup::Area),
    Restore(PathBuf, backup::Preview),
    Aur(aur::Plan),
}

#[derive(Default)]
struct Plans {
    last: u64,
    plans: HashMap<u64, Plan>,
}
static PLANS: LazyLock<Mutex<Plans>> = LazyLock::new(Mutex::default);

pub fn keep(plan: Plan) -> u64 {
    let mut plans = PLANS.lock().unwrap_or_else(|e| e.into_inner());
    plans.last += 1;
    let token = plans.last;
    plans.plans.insert(token, plan);
    // Dismissed dialogs leave plans behind; only recent ones can still be used.
    plans.plans.retain(|t, _| t + 200 > token);
    token
}
pub fn get(token: u64) -> Option<Plan> {
    PLANS.lock().unwrap_or_else(|e| e.into_inner()).plans.get(&token).cloned()
}
/// A plan runs once.
pub fn take(token: u64) -> Option<Plan> {
    PLANS.lock().unwrap_or_else(|e| e.into_inner()).plans.remove(&token)
}
