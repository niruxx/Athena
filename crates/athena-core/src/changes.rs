//! What a transaction will do to each package, read from the package
//! managers' own plans. A plan that isn't understood completely gives `None`,
//! so the UI can show its text instead of a list with something missing.
use std::sync::LazyLock;

use regex::Regex;

use crate::process::lines;

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Change {
    /// install, remove, update, downgrade or reinstall.
    pub action: &'static str,
    pub name: String,
    /// Empty when the source doesn't say.
    pub version: String,
}

impl Change {
    pub fn new(action: &'static str, name: &str, version: &str) -> Self {
        Self { action, name: name.to_owned(), version: version.to_owned() }
    }
    /// From a Flatpak "id/arch/branch".
    pub fn from_ref(action: &'static str, reference: &str) -> Self {
        let mut parts = reference.split('/');
        Self::new(action, parts.next().unwrap_or(reference), parts.nth(1).unwrap_or(""))
    }
}

/// Why a package manager won't do something.
#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct Refusal {
    /// Installed packages that need what would go or change.
    pub needed_by: Vec<String>,
    /// Its own explanation, without the prefixes.
    pub reason: String,
}

/// What pacman printed when it couldn't prepare a transaction.
pub fn pacman_refusal(text: &str) -> Refusal {
    static NEEDED: LazyLock<Regex> = LazyLock::new(|| Regex::new(r"breaks dependency '.*' required by (\S+)$").unwrap());
    let mut refusal = Refusal::default();
    let mut reasons = Vec::new();
    for line in lines(text).map(str::trim) {
        if let Some(name) = NEEDED.captures(line).map(|m| m[1].to_owned()) {
            if !refusal.needed_by.contains(&name) {
                refusal.needed_by.push(name);
            }
        } else if let Some(reason) = line.strip_prefix("error: ").or_else(|| line.strip_prefix(":: ")) {
            reasons.push(reason);
        }
    }
    refusal.reason = reasons.join("\n");
    refusal
}

/// pacman's "name version" per line.
pub fn pacman(action: &'static str, text: &str) -> Option<Vec<Change>> {
    lines(text)
        .map(|l| match l.split_whitespace().collect::<Vec<_>>()[..] {
            [name, version] => Some(Change::new(action, name, version)),
            _ => None,
        })
        .collect()
}

/// The table `dnf --assumeno` prints: a heading for each action, and rows of
/// name, architecture, version, repository and size.
pub fn dnf(text: &str) -> Option<Vec<Change>> {
    let (mut action, mut changes) = (None, Vec::new());
    for line in lines(text) {
        if line.starts_with("Transaction Summary") {
            break;
        }
        if line.trim() == "Nothing to do." {
            return Some(Vec::new());
        }
        if !line.starts_with(' ') {
            if line.ends_with(':') && line != "Updating and loading repositories:" {
                action = Some(match line.split([' ', ':']).next()? {
                    "Installing" => "install",
                    "Removing" => "remove",
                    "Upgrading" => "update",
                    "Downgrading" => "downgrade",
                    "Reinstalling" => "reinstall",
                    _ => return None,
                });
            }
            continue;
        }
        let Some(action) = action else { continue };
        let fields: Vec<&str> = line.split_whitespace().collect();
        if fields[0] == "replacing" {
            continue;
        }
        if fields.len() < 4 {
            return None;
        }
        changes.push(Change::new(action, fields[0], fields[2].trim_start_matches("0:")));
    }
    if changes.is_empty() { None } else { Some(changes) }
}

/// `apt-get --dry-run`: "Inst name [old] (new …)" and "Remv name [old]".
pub fn apt(text: &str) -> Option<Vec<Change>> {
    static ROW: LazyLock<Regex> = LazyLock::new(|| Regex::new(r"^(Inst|Remv|Purg) (\S+)(?: \[([^\]]*)\])?(?: \((\S+))?").unwrap());
    let changes: Vec<Change> = lines(text)
        .filter_map(|l| ROW.captures(l))
        .map(|m| {
            let part = |i| m.get(i).map_or("", |p| p.as_str());
            match (&m[1], part(3)) {
                ("Inst", "") => Change::new("install", &m[2], part(4)),
                ("Inst", _) => Change::new("update", &m[2], part(4)),
                (_, old) => Change::new("remove", &m[2], old),
            }
        })
        .collect();
    if changes.is_empty() && !text.contains(" 0 to remove") { None } else { Some(changes) }
}

/// The table `flatpak uninstall` prints before it asks: number, ID, branch,
/// sometimes architecture, and "r".
pub fn flatpak_removals(text: &str) -> Option<Vec<Change>> {
    static ROW: LazyLock<Regex> = LazyLock::new(|| Regex::new(r"^\s*\d+\.\s+(?:\[.\]\s+)?(\S+)\s+(\S+)(?:\s+\S+)?\s+r\s*$").unwrap());
    static NUMBERED: LazyLock<Regex> = LazyLock::new(|| Regex::new(r"^\s*\d+\.\s").unwrap());
    if text.contains("Nothing unused to uninstall") {
        return Some(Vec::new());
    }
    let changes: Option<Vec<Change>> = lines(text)
        .filter(|l| NUMBERED.is_match(l))
        .map(|l| ROW.captures(l).map(|m| Change::new("remove", &m[1], &m[2])))
        .collect();
    changes.filter(|c| !c.is_empty())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn pacman_lines() {
        assert_eq!(pacman("install", "vlc 3.0-1\nlua 5.4-2\n").unwrap()[1], Change::new("install", "lua", "5.4-2"));
        assert_eq!(pacman("install", ""), Some(vec![]));
        assert_eq!(pacman("install", "something else entirely"), None);
    }
    #[test]
    fn pacman_refusals() {
        // From pacman 7.
        let refusal = pacman_refusal(
            ":: removing qt6-base breaks dependency 'qt6-base' required by ark\n:: removing qt6-base breaks dependency 'qt6-base>=6.8' required by attica\n:: removing qt6-base breaks dependency 'qt6-base' required by ark\nerror: failed to prepare transaction (could not satisfy dependencies)\n",
        );
        assert_eq!(refusal.needed_by, ["ark", "attica"]);
        let refusal = pacman_refusal("error: target not found: nosuchpkg\n");
        assert!(refusal.needed_by.is_empty());
        assert_eq!(refusal.reason, "target not found: nosuchpkg");
    }
    #[test]
    fn dnf_table() {
        // From dnf5 5.4.6 on Fedora 45.
        let text = "Package                  Arch   Version           Repository                            Size
Upgrading:
 vim-data                noarch 2:9.2.1514-1.fc45 updates                           10.2 KiB
   replacing vim-data    noarch 2:9.2.1202-1.fc45 b704409885364945b3d86ac354cb16b4  10.2 KiB
Installing:
 vim-enhanced            x86_64 2:9.2.1514-1.fc45 updates                            4.6 MiB
Installing dependencies:
 which                   x86_64 0:2.26-1.fc45     updates                           83.4 KiB

Transaction Summary:
 Installing:         2 packages
";
        assert_eq!(
            dnf(text).unwrap(),
            [
                Change::new("update", "vim-data", "2:9.2.1514-1.fc45"),
                Change::new("install", "vim-enhanced", "2:9.2.1514-1.fc45"),
                Change::new("install", "which", "2.26-1.fc45"),
            ]
        );
        assert_eq!(dnf("Nothing to do.\n"), Some(vec![]));
        assert_eq!(dnf("Removing unused dependencies:\n a x86_64 0:1-1 fedora 1 KiB\n").unwrap()[0].action, "remove");
        // Anything unknown means the list could be incomplete.
        assert_eq!(dnf("Installing:\n a x86_64 1-1 fedora 1 KiB\nSkipping packages with conflicts:\n b x86_64 1-1 fedora 1 KiB\n"), None);
        assert_eq!(dnf("Installing:\n a-very-long-name\n     x86_64 1-1 fedora 1 KiB\n"), None);
        assert_eq!(dnf(""), None);
    }
    #[test]
    fn apt_simulation() {
        let text = "The following NEW packages will be installed:\n  vlc\nInst libc6 [2.40-1] (2.41-1 Debian:13/stable [amd64])\nInst vlc (3.0.21-1 Debian:13/stable [amd64])\nRemv old [1.0]\nConf vlc (3.0.21-1 Debian:13/stable [amd64])\n";
        assert_eq!(apt(text).unwrap(), [Change::new("update", "libc6", "2.41-1"), Change::new("install", "vlc", "3.0.21-1"), Change::new("remove", "old", "1.0")]);
        assert_eq!(apt("0 upgraded, 0 newly installed, 0 to remove and 3 not upgraded.\n"), Some(vec![]));
        assert_eq!(apt("E: Unable to locate package"), None);
    }
    #[test]
    fn flatpak_table() {
        let text = "\n\nID                          Branch  Arch    Op\n 1.     org.kde.Platform    6.7     x86_64  r\n 2. [ ] org.gnome.Platform\t47\tr\n\nProceed with these changes to the system installation? [Y/n]: n\n";
        assert_eq!(flatpak_removals(text).unwrap(), [Change::new("remove", "org.kde.Platform", "6.7"), Change::new("remove", "org.gnome.Platform", "47")]);
        assert_eq!(flatpak_removals("Nothing unused to uninstall\n"), Some(vec![]));
        assert_eq!(flatpak_removals(" 1. unexpected\n"), None);
        assert_eq!(flatpak_removals("error: broken"), None);
        assert_eq!(Change::from_ref("remove", "org.kde.Platform/x86_64/6.7"), Change::new("remove", "org.kde.Platform", "6.7"));
    }
}
