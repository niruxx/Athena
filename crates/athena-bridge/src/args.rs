//! Reading JSON arguments.
use serde_json::Value;

pub fn text(args: &Value, key: &str) -> String {
    args[key].as_str().unwrap_or_default().to_owned()
}
pub fn flag(args: &Value, key: &str) -> bool {
    args[key].as_bool().unwrap_or(false)
}
/// Qt sends numbers as doubles.
pub fn number(args: &Value, key: &str) -> u64 {
    args[key].as_f64().filter(|n| *n >= 0.0).unwrap_or(0.0) as u64
}
pub fn strings(value: &Value) -> Vec<String> {
    value.as_array().into_iter().flatten().filter_map(|v| v.as_str().map(str::to_owned)).collect()
}
