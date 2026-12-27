//! Package and catalog records, in the shape the Qt models expect.
use std::collections::{BTreeMap, HashMap};

use athena_core::catalog::{self, Catalog};
use athena_core::{PackageInfo, process};
use serde_json::{Value, json};

use crate::args::{flag, number, strings, text};
use crate::service::{Answer, Sources, sources};

/// Bytes in "149.6 MiB", for sorting and totals. 0 when unknown.
pub fn bytes(size: &str) -> f64 {
    let size = size.replace('\u{a0}', " ");
    let split = size.find(|c: char| !c.is_ascii_digit() && c != '.' && c != ',').unwrap_or(size.len());
    let number = size[..split].replace(',', "").parse::<f64>().unwrap_or(0.0);
    let unit = size[split..].trim().to_ascii_lowercase();
    number
        * match unit.chars().next() {
            Some('k') => 1024.0,
            Some('m') => 1024f64.powi(2),
            Some('g') => 1024f64.powi(3),
            Some('t') => 1024f64.powi(4),
            _ => 1.0,
        }
}

pub fn record(source: usize, key: &str, package: &PackageInfo, catalog: &Catalog) -> Value {
    let app = catalog.find(&package.name);
    json!({
        "key": format!("{source}|{}|{}|{}", package.name, package.repository, package.install_ref),
        "source": source,
        "sourceKey": key,
        "name": package.name,
        "title": app.map(|a| a.name.as_str()).unwrap_or(&package.name),
        "summary": app.map(|a| a.summary.as_str()).filter(|s| !s.is_empty()).unwrap_or(&package.description),
        "icon": app.map(|a| a.icon.as_str()).unwrap_or_default(),
        "isApp": app.is_some(),
        "installed": package.installed,
        "installedVersion": package.installed_version,
        "availableVersion": package.available_version,
        "architecture": package.architecture,
        "repository": package.repository,
        "size": package.size,
        "sizeBytes": bytes(&package.size),
        "installRef": package.install_ref,
        "homepage": package.homepage_url,
    })
}

fn records(all: &Sources, source: usize, packages: &[PackageInfo]) -> Vec<Value> {
    let catalog = catalog::current();
    packages.iter().map(|p| record(source, all[source].key(), p, &catalog)).collect()
}

pub fn installed(args: &Value) -> Answer {
    let (all, source) = sources(args)?;
    Ok(records(&all, source, &all[source].list_installed()).into())
}

pub fn updates(args: &Value) -> Answer {
    let (all, source) = sources(args)?;
    let updates = all[source].list_updates();
    let extras = if updates.is_empty() {
        HashMap::new()
    } else {
        all[source].package_extras(&updates.iter().map(|p| p.name.clone()).collect::<Vec<_>>())
    };
    let catalog = catalog::current();
    let mut list = records(&all, source, &updates);
    for (record, package) in list.iter_mut().zip(&updates) {
        if let Some(extra) = extras.get(&package.name) {
            record["downloadSize"] = json!(extra.download_size);
            record["downloadBytes"] = json!(bytes(&extra.download_size));
            record["licenses"] = json!(extra.licenses);
            if package.repository.is_empty() || package.repository == "installed" {
                record["repository"] = json!(extra.repository);
            }
        }
        if let Some(app) = catalog.find(&package.name) {
            record["category"] = json!(category_label(&app.categories));
            // Only notes for the version on offer: a catalog can lag behind.
            let version = &app.release.version;
            if !version.is_empty() && !app.release.notes.is_empty() && package.available_version.contains(version.as_str()) {
                record["changes"] = json!(app.release.notes);
            }
        }
    }
    Ok(list.into())
}

/// Every pending update as "source:name:version", for background checks. They
/// can run before a window, and so before `init`.
pub fn update_names(args: &Value) -> Answer {
    let mut backends = athena_core::distro::all_backends();
    crate::service::retain_enabled(&mut backends, args);
    let mut names: Vec<String> = backends
        .iter()
        .flat_map(|b| b.list_updates().into_iter().map(|p| format!("{}:{}:{}", b.key(), p.name, p.available_version)).collect::<Vec<_>>())
        .collect();
    names.sort();
    names.dedup();
    Ok(names.into())
}

/// `rank` sorts exact names first, then names starting with the query, then
/// names containing it, then the rest.
pub fn rank(name: &str, needle: &str) -> String {
    let (name, needle) = (name.to_lowercase(), needle.to_lowercase());
    let tier = if name == needle {
        0
    } else if name.starts_with(&needle) {
        1
    } else if name.contains(&needle) {
        2
    } else {
        3
    };
    format!("{tier}{name}")
}

/// `mode`: "name" (or description), "provides", "requires".
pub fn search(args: &Value) -> Answer {
    let (all, source) = sources(args)?;
    let query = text(args, "query");
    let packages = match text(args, "mode").as_str() {
        "provides" => all[source].dependency_query(&query, false),
        "requires" => all[source].dependency_query(&query, true),
        _ => all[source].search(&query),
    };
    let mut list = records(&all, source, &packages);
    for (record, package) in list.iter_mut().zip(&packages) {
        record["rank"] = json!(rank(&package.name, &query));
    }
    Ok(list.into())
}

fn category_label(categories: &[String]) -> &'static str {
    catalog::CATEGORIES
        .iter()
        .skip(1)
        .find(|(key, _)| categories.iter().any(|c| c == key))
        .map(|(_, label)| *label)
        .unwrap_or_default()
}

fn native(all: &crate::service::Sources) -> &'static str {
    all.iter().map(|b| b.key()).find(|k| matches!(*k, "pacman" | "apt" | "dnf")).unwrap_or("")
}

/// Whether the catalog on disk differs from the loaded one.
pub fn catalog_changed() -> Answer {
    Ok(catalog::changed(native(&crate::service::all())).into())
}

/// Loads the AppStream catalogs. `reload` false answers from memory when
/// there's something in it.
pub fn catalog_apps(args: &Value) -> Answer {
    let all = crate::service::all();
    let native = native(&all);
    let current = catalog::current();
    let catalog = if flag(args, "reload") || current.apps.is_empty() { catalog::reload(native) } else { current };
    let mut apps: Vec<(String, Value)> = Vec::new();
    for app in &catalog.apps {
        let offers: Vec<Value> = app
            .offers
            .iter()
            .filter_map(|offer| {
                let source = all.iter().position(|b| b.key() == offer.backend)?;
                let package = catalog::package(app, offer);
                Some(json!({
                    "source": source,
                    "sourceKey": offer.backend,
                    "name": package.name,
                    "repository": package.repository,
                    "architecture": package.architecture,
                    "installRef": package.install_ref,
                }))
            })
            .collect();
        if offers.is_empty() {
            continue;
        }
        apps.push((
            app.name.to_lowercase(),
            json!({
                "key": app.id,
                "name": app.id,
                "title": app.name,
                "summary": app.summary,
                "icon": app.icon,
                "isApp": true,
                "categories": app.categories,
                "category": category_label(&app.categories),
                "released": app.release.timestamp,
                "hasScreenshots": !app.screenshots.is_empty(),
                "offers": offers,
            }),
        ));
    }
    apps.sort_by(|a, b| a.0.cmp(&b.0));
    Ok(json!({ "apps": apps.into_iter().map(|(_, app)| app).collect::<Vec<_>>(), "warnings": catalog.warnings }))
}

pub fn categories() -> Answer {
    Ok(catalog::CATEGORIES.iter().map(|(key, label)| json!({ "key": key, "label": label })).collect::<Vec<_>>().into())
}

/// Install state, size and version for the catalog's offers, by
/// "source key|package". Takes a while on native sources, so it loads after
/// the catalog shows.
pub fn catalog_state(args: &Value) -> Answer {
    let (all, source) = sources(args)?;
    let (backend, key) = (&all[source], all[source].key());
    let mut state: BTreeMap<String, (bool, String, String)> = BTreeMap::new();
    for p in backend.list_installed() {
        state.insert(p.name, (true, p.size, p.installed_version));
    }
    let mut fill = |name: String, size: String, version: String| {
        let entry = state.entry(name).or_default();
        if entry.1.is_empty() {
            entry.1 = size;
        }
        if entry.2.is_empty() {
            entry.2 = version;
        }
    };
    if key == "flatpak" {
        let columns = "--columns=application,installed-size,version";
        let out = process::run("flatpak", &["remote-ls", "--cached", "--app", columns], process::LONG);
        for line in out.stdout.lines() {
            let mut fields = line.split('\t');
            if let (Some(name), Some(size)) = (fields.next(), fields.next()) {
                fill(name.into(), size.replace('\u{a0}', " "), fields.next().unwrap_or_default().into());
            }
        }
    } else if matches!(key, "pacman" | "apt" | "dnf") {
        let catalog = catalog::current();
        let mut names: Vec<String> =
            catalog.apps.iter().flat_map(|a| &a.offers).filter(|o| o.backend == key).map(|o| o.package.clone()).collect();
        names.sort();
        names.dedup();
        for chunk in names.chunks(400) {
            for p in backend.package_details(chunk) {
                fill(p.name, p.size, p.available_version);
            }
        }
    }
    Ok(state
        .into_iter()
        .map(|(name, (installed, size, version))| {
            (format!("{key}|{name}"), json!({ "installed": installed, "sizeBytes": bytes(&size), "size": size, "version": version }))
        })
        .collect::<serde_json::Map<_, _>>()
        .into())
}

pub fn groups(args: &Value) -> Answer {
    let (all, source) = sources(args)?;
    Ok(all[source]
        .list_groups()
        .into_iter()
        .map(|g| {
            json!({ "source": source, "sourceKey": all[source].key(), "id": g.id, "name": g.name, "description": g.description, "meta": g.is_meta, "installed": g.installed })
        })
        .collect::<Vec<_>>()
        .into())
}

/// A group's members, including those of its sub-groups.
pub fn group(args: &Value) -> Answer {
    let (all, source) = sources(args)?;
    let mut group = all[source].group_details(&text(args, "id"), flag(args, "meta"));
    for child in group.sub_groups.clone() {
        group.packages.extend(all[source].group_details(&child, false).packages);
    }
    group.packages.sort();
    group.packages.dedup();
    let installed: std::collections::HashSet<String> = all[source].list_installed().into_iter().map(|p| p.name).collect();
    Ok(json!({
        "name": group.name,
        "description": group.description,
        "packages": group.packages.iter().map(|name| json!({ "name": name, "installed": installed.contains(name) })).collect::<Vec<_>>(),
    }))
}

/// A local file for an icon or screenshot: remote ones are fetched once and
/// cached, JPEG XL ones converted when `convert` is set.
pub fn image(args: &Value) -> Answer {
    let cache = crate::tools::cache_dir().join(if flag(args, "screenshot") { "screenshots" } else { "icons" });
    let location = text(args, "location");
    let path = if location.starts_with("https://") {
        athena_core::media::cache_image(&location, &cache).ok_or("Image unavailable")?
    } else {
        std::path::PathBuf::from(location)
    };
    let path = if flag(args, "convert") {
        athena_core::media::decoded_image(&path, &crate::tools::cache_dir().join("decoded-icons")).ok_or("Unsupported image")?
    } else {
        path
    };
    Ok(path.to_string_lossy().into())
}

/// A history entry without what the date and source columns already say.
fn event(entry: &athena_core::history::Entry) -> String {
    let text = entry.summary.replace(&entry.date, "");
    let lines = text
        .lines()
        .map(|line| line.trim_start_matches("[]").trim_start_matches(" [ALPM]").trim())
        .filter(|line| !matches!(*line, "" | "Start-Date:" | "End-Date:"));
    lines.collect::<Vec<_>>().join(" · ")
}

/// The five newest history entries are enough for Home; History asks for all.
pub fn timeline(args: &Value) -> Answer {
    let limit = number(args, "limit") as usize;
    let skip = strings(&args["skip"]);
    let mut entries: Vec<_> = crate::service::all()
        .iter()
        // The AUR's history is pacman's own log.
        .filter(|b| b.key() != "aur" && !skip.contains(&b.key().to_owned()))
        .flat_map(|b| athena_core::history::parse(b.key(), &b.recent_history()))
        .collect();
    athena_core::history::sort(&mut entries);
    if limit > 0 {
        entries.truncate(limit);
    }
    Ok(entries
        .into_iter()
        .map(|e| json!({ "timestamp": e.timestamp, "date": e.date, "source": e.source, "summary": e.summary, "event": event(&e) }))
        .collect::<Vec<_>>()
        .into())
}

pub fn history(args: &Value) -> Answer {
    let (all, source) = sources(args)?;
    Ok(all[source].recent_history().into())
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn history_events_drop_the_date() {
        let line = "[2026-12-25T20:15:12-0600] [ALPM] upgraded rust (1:1.100.1-2 -> 1:1.101.0-1)";
        let entries = athena_core::history::parse("pacman", line);
        assert_eq!(event(&entries[0]), "upgraded rust (1:1.100.1-2 -> 1:1.101.0-1)");
        let entries = athena_core::history::parse("flatpak", "2026-02-03 11:30:00\tinstall\torg.example.App");
        assert_eq!(event(&entries[0]), "install\torg.example.App");
    }
    #[test]
    fn sizes_parse_in_every_format_the_tools_print() {
        assert_eq!(bytes("1.50 KiB"), 1536.0);
        assert_eq!(bytes("2 MB"), 2.0 * 1048576.0);
        assert_eq!(bytes("1.5\u{a0}GB"), 1.5 * 1073741824.0);
        assert_eq!(bytes("812 bytes"), 812.0);
        assert_eq!(bytes(""), 0.0);
    }
    #[test]
    fn exact_names_rank_first() {
        let mut names = vec!["libfirefox", "firefox-i18n", "zebra", "firefox"];
        names.sort_by_key(|n| rank(n, "Firefox"));
        assert_eq!(names, ["firefox", "firefox-i18n", "libfirefox", "zebra"]);
    }
}
