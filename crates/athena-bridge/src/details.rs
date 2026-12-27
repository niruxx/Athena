//! One package's page: its facts, and the other places it's available.
use std::collections::HashSet;

use athena_core::{PackageInfo, backends::FlatpakBackend, catalog, media, process, versions};
use serde_json::{Value, json};

use crate::args::{flag, text};
use crate::packages::record;
use crate::plans::{self, Plan};
use crate::service::{Answer, sources};

fn requested(args: &Value) -> PackageInfo {
    PackageInfo {
        name: text(args, "name"),
        repository: text(args, "repository"),
        install_ref: text(args, "installRef"),
        architecture: text(args, "architecture"),
        ..Default::default()
    }
}

/// Access that reaches well outside the sandbox.
pub fn broad(value: &str) -> bool {
    matches!(value.split(':').next().unwrap_or(value), "host" | "home" | "host-os" | "host-etc" | "all" | "system-bus" | "session-bus" | "x11")
        || value == "org.freedesktop.Flatpak"
}

fn sandbox(app: &str) -> Vec<Value> {
    let p = FlatpakBackend::permissions(app);
    let sorted = |set: HashSet<String>| {
        let mut list: Vec<_> = set.into_iter().collect();
        list.sort();
        list
    };
    [
        ("shared", sorted(p.shared)),
        ("sockets", sorted(p.sockets)),
        ("devices", sorted(p.devices)),
        ("files", p.filesystems),
        ("session", p.session_bus_talk),
        ("system", p.system_bus_talk),
    ]
    .into_iter()
    .filter(|(_, values)| !values.is_empty())
    .map(|(kind, values)| json!({ "kind": kind, "broad": values.iter().any(|v| broad(v)), "values": values }))
    .collect()
}

pub fn details(args: &Value) -> Answer {
    let (all, source) = sources(args)?;
    let (backend, asked) = (&all[source], requested(args));
    let name = asked.name.clone();
    let metadata = media::metadata(&name);
    let mut package = backend.package_details(std::slice::from_ref(&name)).into_iter().next().unwrap_or_else(|| asked.clone());
    package.install_ref = asked.install_ref.clone();
    if backend.key() == "flatpak" {
        if !asked.architecture.is_empty() {
            package.architecture = asked.architecture.clone();
        }
        // "user:flathub" names one installation; ask that one, not whichever has it.
        if let Some((scope, _)) = asked.repository.split_once(':') {
            if matches!(scope, "user" | "system") || scope.starts_with("installation=") {
                let reference = if asked.install_ref.is_empty() { &name } else { &asked.install_ref };
                let info = process::run("flatpak", &["info", &format!("--{scope}"), "--", reference], process::SHORT);
                package.installed = info.success();
                package.installed_version = info
                    .stdout
                    .lines()
                    .find_map(|l| l.trim().strip_prefix("Version:"))
                    .filter(|_| info.success())
                    .map(|v| v.trim().to_owned())
                    .unwrap_or_default();
            }
            package.repository = asked.repository.clone();
        }
    }
    if package.long_description.is_empty() || package.long_description == package.description {
        package.long_description = if metadata.description.is_empty() { package.long_description } else { metadata.description };
    }
    if package.homepage_url.is_empty() {
        package.homepage_url = metadata.homepage;
    }
    let extras = backend.package_extras(std::slice::from_ref(&name)).remove(&name).unwrap_or_default();
    let catalog = catalog::current();
    let app = catalog.find(&name);
    let mut result = record(source, backend.key(), &package, &catalog);
    if package.repository.is_empty() || package.repository == "installed" {
        result["repository"] = json!(extras.repository);
    }
    let homepage = &package.homepage_url;
    let web = homepage.starts_with("https://") || homepage.starts_with("http://");
    let more = json!({
        "description": package.long_description,
        "homepage": if web { homepage.as_str() } else { "" },
        "screenshots": metadata.screenshots,
        "downloadSize": extras.download_size,
        "installedSize": extras.installed_size,
        "licenses": if extras.licenses.is_empty() { app.map(|a| a.license.clone()).unwrap_or_default() } else { extras.licenses },
        "developer": app.map(|a| a.developer.clone()).unwrap_or_default(),
        "maintainer": extras.maintainer,
        "groups": extras.groups,
        "dependencies": extras.dependencies,
        "buildDate": extras.build_date,
        "categories": app.map(|a| a.categories.clone()).unwrap_or_default(),
        "release": app.filter(|a| !a.release.version.is_empty()).map(|a| json!({ "version": a.release.version, "timestamp": a.release.timestamp, "notes": a.release.notes })),
        "sandbox": if backend.key() == "flatpak" && package.installed { sandbox(&name) } else { vec![] },
    });
    if let (Some(result), Some(more)) = (result.as_object_mut(), more.as_object()) {
        result.extend(more.clone());
    }
    Ok(result)
}

/// Every source, remote and branch offering the same app.
pub fn alternatives(args: &Value) -> Answer {
    let (all, source) = sources(args)?;
    let asked = requested(args);
    let catalog = catalog::current();
    let mut found: Vec<(usize, PackageInfo)> = Vec::new();
    if let Some(app) = catalog.find(&asked.name) {
        for offer in &app.offers {
            if let Some(source) = all.iter().position(|b| b.key() == offer.backend) {
                found.push((source, catalog::package(app, offer)));
            }
        }
        let present: HashSet<usize> = found.iter().map(|(s, _)| *s).collect();
        let mut names: Vec<String> = app.offers.iter().map(|o| o.package.clone()).collect();
        names.push(app.id.trim_end_matches(".desktop").to_owned());
        names.sort();
        names.dedup();
        for (source, backend) in all.iter().enumerate().filter(|(s, _)| !present.contains(s)) {
            let mut candidates = names.clone();
            if backend.key() == "aur" {
                candidates.extend(names.iter().filter(|n| !n.contains('.') && !n.ends_with("-bin")).map(|n| format!("{n}-bin")));
            }
            found.extend(
                backend.package_details(&candidates).into_iter().filter(|p| candidates.contains(&p.name)).map(|p| (source, p)),
            );
        }
    } else {
        let metadata = media::metadata(&asked.name);
        let mut names = metadata.packages;
        names.extend([metadata.id, asked.name.clone()].into_iter().filter(|n| !n.is_empty()));
        names.sort();
        names.dedup();
        for (source, backend) in all.iter().enumerate() {
            found.extend(backend.package_details(&names).into_iter().filter(|p| names.contains(&p.name)).map(|p| (source, p)));
        }
    }
    let same = |(s, p): &(usize, PackageInfo)| {
        *s == source && p.name == asked.name && p.repository == asked.repository && p.install_ref == asked.install_ref
    };
    let mut selected = found.iter().position(same);
    if selected.is_none() {
        // The same package under the name the caller used ("installed" for a repository).
        selected = found.iter().position(|(s, p)| *s == source && p.name == asked.name && asked.install_ref.is_empty());
    }
    if selected.is_none() {
        found.push((source, asked));
        selected = Some(found.len() - 1);
    }
    let offers: Vec<Value> = found
        .iter()
        .map(|(source, p)| {
            let mut offer = record(*source, all[*source].key(), p, &catalog);
            offer["branch"] = json!(p.install_ref.split('/').nth(3).unwrap_or_default());
            offer
        })
        .collect();
    Ok(json!({ "selected": selected, "offers": offers }))
}

/// Other versions of a pacman package. `archive` asks the Arch Linux Archive.
pub fn versions(args: &Value) -> Answer {
    let name = text(args, "name");
    let mut found = if flag(args, "archive") { versions::archive(&name) } else { versions::cached(&name) };
    found.sort_by(|a, b| b.version.cmp(&a.version));
    Ok(found
        .iter()
        .filter_map(|v| {
            let command = versions::install(v)?;
            Some(json!({
                "version": v.version,
                "architecture": v.architecture,
                "location": v.location,
                "commands": [command.display()],
                "changes": [{ "action": "install", "name": name, "version": v.version, "extra": false }],
                "token": plans::keep(Plan::Commands(vec![command])),
            }))
        })
        .collect::<Vec<_>>()
        .into())
}

pub fn build_files(args: &Value) -> Answer {
    let files = athena_core::aur::view_build_files(&text(args, "name"), flag(args, "aur"))?;
    Ok(files.into_iter().map(|f| json!({ "name": f.name, "text": f.text })).collect::<Vec<_>>().into())
}
