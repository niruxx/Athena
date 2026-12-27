//! Working out what an install, removal or update will do, before anything
//! runs.
use std::path::Path;

use athena_core::changes::Change;
use athena_core::{Backend, Command, aur, distro, process, source_tools};
use serde_json::{Value, json};

use crate::args::{number, strings, text};
use crate::plans::{self, Plan};
use crate::service::{Answer, all, position, sources};

/// A plan as the UI sees it: what will run, and the token to run it with.
pub fn plan(commands: Vec<Command>) -> Value {
    let shown: Vec<String> = commands.iter().map(Command::display).collect();
    json!({ "token": plans::keep(Plan::Commands(commands)), "commands": shown })
}

/// `extra`: not asked for, but part of the change.
pub fn shown(change: &Change, extra: bool) -> Value {
    json!({ "action": change.action, "name": change.name, "version": change.version, "extra": extra })
}

fn commands(backend: &dyn Backend, kind: &str, names: &[String]) -> Result<Vec<Command>, String> {
    Ok(match kind {
        "install" => backend.install_commands(names),
        "remove" => backend.remove_commands(names),
        "reinstall" => backend.reinstall_commands(names),
        // Arch doesn't support partial upgrades: any pacman update is a full one.
        "update" if backend.key() == "pacman" => backend.upgrade_commands(&[]),
        "update" => backend.upgrade_commands(names),
        _ => return Err(format!("Unknown action “{kind}”")),
    })
}

/// `kind` install, remove, reinstall or update; `groups` of `{source, names}`
/// (no names: everything, for updates); `items`, catalog choices bound to a
/// Flatpak installation and branch.
///
/// `changes` lists every package, or is null when a source's plan couldn't be
/// read: then `plan` has its text. Updates are left to the caller, who knows
/// both versions.
///
/// `refused` means nothing can run: `changes` are the installed packages in
/// the way.
///
/// AUR packages come back in `aur`: they go through review instead.
pub fn prepare(args: &Value) -> Answer {
    let all = all();
    let kind = text(args, "kind");
    let (mut run, mut text_parts, mut aur_names) = (Vec::new(), Vec::new(), Vec::<String>::new());
    let (mut changes, mut readable) = (Vec::new(), true);
    let action = match kind.as_str() {
        "install" => "install",
        "remove" => "remove",
        "reinstall" => "reinstall",
        _ => "update",
    };
    let (mut count, mut full, mut pending, mut wants_aur_updates) = (0usize, false, 0usize, false);

    for item in args["items"].as_array().into_iter().flatten() {
        let (_, source) = sources(item)?;
        let (name, repository, reference) = (text(item, "name"), text(item, "repository"), text(item, "installRef"));
        if all[source].key() != "flatpak" {
            return Err("Only Flatpak items carry an installation.".into());
        }
        run.extend(source_tools::flatpak_commands(&kind, &name, &repository, &reference).ok_or("Invalid Flatpak installation source.")?);
        text_parts.push(format!("{name}\n  {repository}"));
        changes.push(shown(&Change::new(action, &name, ""), false));
        count += 1;
    }
    for group in args["groups"].as_array().into_iter().flatten() {
        let (_, source) = sources(group)?;
        let (backend, names) = (all[source].as_ref(), strings(&group["names"]));
        if names.iter().any(|n| n.is_empty() || n.starts_with('-')) {
            return Err("Invalid package name.".into());
        }
        if names.is_empty() && kind != "update" {
            continue;
        }
        if backend.key() == "aur" && kind != "remove" {
            wants_aur_updates |= names.is_empty();
            aur_names.extend(names);
            continue;
        }
        if backend.key() == "pacman" {
            match kind.as_str() {
                "update" => full = true,
                // -S fetches the repository's version. With an update pending
                // that's a newer one: a partial upgrade.
                "reinstall" => {
                    let updates = backend.list_updates();
                    if let Some(p) = names.iter().find(|n| updates.iter().any(|u| u.name == **n)) {
                        return Err(format!("{p} has a pending update, so reinstalling it would upgrade only part of the system. Update the system first."));
                    }
                }
                "install" => pending = backend.list_updates().len(),
                _ => {}
            }
        }
        let preview = match kind.as_str() {
            "install" => backend.preview_install(&names),
            "remove" => backend.preview_remove(&names),
            _ => Default::default(),
        };
        if let Some(refusal) = preview.refusal {
            if refusal.needed_by.is_empty() {
                return Err(if refusal.reason.is_empty() { "The package manager can't do this.".into() } else { refusal.reason });
            }
            let needed_by: Vec<Value> = refusal.needed_by.iter().map(|n| shown(&Change::new("needed", n, ""), false)).collect();
            return Ok(json!({ "refused": true, "changes": needed_by }));
        }
        match preview.changes {
            Some(list) if !list.is_empty() => changes.extend(list.iter().map(|c| shown(c, !names.contains(&c.name)))),
            _ if preview.available && !preview.plan_text.is_empty() => readable = false,
            _ => changes.extend(names.iter().map(|n| shown(&Change::new(action, n, ""), false))),
        }
        if preview.available && !preview.plan_text.is_empty() {
            text_parts.push(preview.plan_text);
        } else if !names.is_empty() && !(kind == "update" && backend.key() == "pacman") {
            text_parts.push(names.iter().map(|n| format!("  {n}")).collect::<Vec<_>>().join("\n"));
        }
        count += names.len();
        run.extend(commands(backend, &kind, &names)?);
    }
    if wants_aur_updates && let Some(source) = position(&all, "aur") {
        aur_names.extend(all[source].list_updates().into_iter().map(|p| p.name));
    }
    aur_names.sort();
    aur_names.dedup();
    let mut answer = plan(run);
    answer["plan"] = json!(text_parts.join("\n\n"));
    answer["changes"] = if readable { json!(changes) } else { Value::Null };
    answer["count"] = json!(count);
    answer["aur"] = json!(aur_names);
    answer["fullUpgrade"] = json!(full);
    answer["pendingUpdates"] = json!(pending);
    Ok(answer)
}

/// `groups`, `folder`, `dependencies`.
pub fn download(args: &Value) -> Answer {
    let all = all();
    let folder = text(args, "folder");
    if !Path::new(&folder).is_dir() {
        return Err("Choose a local folder.".into());
    }
    let mut run = Vec::new();
    for group in args["groups"].as_array().into_iter().flatten() {
        let (_, source) = sources(group)?;
        let names = strings(&group["names"]);
        if !names.is_empty() {
            run.extend(all[source].download_commands(&names, &folder, args["dependencies"].as_bool().unwrap_or(false)));
        }
    }
    Ok(plan(run))
}

/// The other changes Athena can make, by name.
pub fn named(args: &Value) -> Answer {
    let (what, name, value) = (text(args, "what"), text(args, "name"), text(args, "value"));
    Ok(plan(match what.as_str() {
        "refresh" => all().iter().flat_map(|b| b.refresh_metadata_commands()).collect(),
        "fastest_mirror" => vec![athena_core::arch::fastest_mirror()],
        "snap" => vec![source_tools::snap_command(&value, &name, &text(args, "argument")).ok_or("Enter a valid snap, channel, or interface name.")?],
        "support" => {
            let mut run = Vec::new();
            for (key, install, remove) in [
                ("flatpak", distro::flatpak_install_commands as fn() -> Vec<Command>, distro::flatpak_remove_commands as fn() -> Vec<Command>),
                ("snap", distro::snap_install_commands, distro::snap_remove_commands),
            ] {
                match args[key].as_str() {
                    Some("install") => run.extend(install()),
                    Some("remove") => run.extend(remove()),
                    _ => {}
                }
            }
            run
        }
        "snapshot" => {
            let provider = athena_core::snapshots::Provider::detect().ok_or("Install and configure Snapper or Timeshift.")?;
            match value.as_str() {
                "create" => vec![provider.create("Athena manual snapshot")],
                action => vec![provider.command(action, name.trim())?],
            }
        }
        _ => return Err(format!("Unknown action “{what}”")),
    }))
}

pub fn aur_ready() -> Answer {
    Ok((process::executable_exists("git") && process::executable_exists("makepkg")).into())
}

pub fn aur_prepare(args: &Value) -> Answer {
    let plan = aur::prepare(&strings(&args["names"]))?;
    let units: Vec<Value> = plan
        .units
        .iter()
        .flat_map(|u| {
            u.files.iter().map(|f| json!({ "base": u.base, "name": f.name, "text": f.text, "previous": f.previous, "dependency": u.as_dependencies }))
        })
        .collect();
    Ok(json!({ "token": plans::keep(Plan::Aur(plan)), "files": units }))
}

/// Risky lines in a file, and its diff against the copy approved last time.
pub fn aur_check(args: &Value) -> Answer {
    let current = text(args, "text");
    Ok(json!({
        "risks": aur::risky_lines(&current),
        "diff": args["previous"].as_str().map(|previous| aur::diff(previous, &current)),
    }))
}

/// `texts`: every file as reviewed, in the order `aur_prepare` gave them.
/// Each one must be marked reviewed; anything missing refuses the build.
pub fn aur_approve(args: &Value) -> Answer {
    let token = number(args, "token");
    let Some(Plan::Aur(mut plan)) = plans::get(token) else {
        return Err("This review expired. Start it again.".into());
    };
    let files = args["files"].as_array().cloned().unwrap_or_default();
    let expected: usize = plan.units.iter().map(|u| u.files.len()).sum();
    if expected == 0 || files.len() != expected || files.iter().any(|f| f["reviewed"] != true || !f["text"].is_string()) {
        return Err("Review every file before building.".into());
    }
    for (file, reviewed) in plan.units.iter_mut().flat_map(|u| &mut u.files).zip(&files) {
        file.text = text(reviewed, "text");
    }
    let manifest = aur::approve(&mut plan)?;
    plans::take(token);
    let runner = std::env::current_exe().map_err(|_| "Could not locate Athena's build runner.")?;
    Ok(self::plan(vec![Command::new(
        &runner.to_string_lossy(),
        ["--execute-reviewed-aur".to_owned(), manifest.to_string_lossy().into_owned()],
    )]))
}

#[cfg(test)]
mod tests {
    use super::*;
    use athena_core::backends::{AptBackend, PacmanBackend};

    #[test]
    fn a_pacman_update_is_never_partial() {
        let run = commands(&PacmanBackend, "update", &["firefox".into()]).unwrap();
        assert_eq!(run.len(), 1);
        assert_eq!(run[0].args, ["pacman", "-Syu", "--noconfirm"]);
        // Sources that support single updates keep them.
        assert!(commands(&AptBackend, "update", &["firefox".into()]).unwrap()[0].args.contains(&"firefox".into()));
    }
    #[test]
    fn unreviewed_files_refuse_the_build() {
        let file = |name: &str| aur::BuildFile { name: name.into(), text: "x".into(), previous: None, digest: String::new() };
        let unit = aur::Unit { base: "a".into(), packages: vec!["a".into()], as_dependencies: false, dependency_packages: vec![], files: vec![file("PKGBUILD"), file("a.install")] };
        let token = plans::keep(Plan::Aur(aur::Plan { root: "/nonexistent".into(), units: vec![unit] }));
        for files in [
            json!([]),
            json!([{ "text": "x", "reviewed": true }]),
            json!([{ "text": "x", "reviewed": true }, { "text": "x", "reviewed": false }]),
        ] {
            assert_eq!(aur_approve(&json!({ "token": token, "files": files })).unwrap_err(), "Review every file before building.");
        }
    }
    #[test]
    fn unknown_changes_are_refused() {
        assert!(named(&json!({ "what": "anything" })).is_err());
        assert!(named(&json!({ "what": "snap", "name": "x", "value": "remove" })).is_err());
        assert!(commands(&PacmanBackend, "purge", &[]).is_err());
    }
}
