//! Method names → functions, and the package sources in use.
use std::sync::{Arc, LazyLock, RwLock};

use athena_core::{Backend, arch, backends::DnfBackend, distro, polkit, releases};
use serde_json::{Value, json};

use crate::args::{flag, number};
use crate::{details, packages, sources as pages, tools, transactions};

pub type Answer = Result<Value, String>;
pub type Sources = Vec<Arc<dyn Backend>>;

static SOURCES: LazyLock<RwLock<Arc<Sources>>> = LazyLock::new(RwLock::default);

pub fn all() -> Arc<Sources> {
    SOURCES.read().unwrap_or_else(|e| e.into_inner()).clone()
}
/// The sources, and the one `args.source` names.
pub fn sources(args: &Value) -> Result<(Arc<Sources>, usize), String> {
    let all = all();
    let source = args["source"].as_f64().filter(|n| *n >= 0.0).ok_or("No package source given")? as usize;
    if source < all.len() { Ok((all, source)) } else { Err("This package source is not enabled.".into()) }
}
pub fn position(all: &Sources, key: &str) -> Option<usize> {
    all.iter().position(|b| b.key() == key)
}

pub fn label(key: &str) -> &str {
    match key {
        "dnf" => "DNF",
        "apt" => "APT",
        "flatpak" => "Flatpak",
        "snap" => "Snap",
        "aur" => "AUR",
        other => other,
    }
}

/// Drops the optional sources the user turned off.
pub fn retain_enabled(backends: &mut Sources, args: &Value) {
    backends.retain(|b| match b.key() {
        key @ ("aur" | "flatpak" | "snap") => flag(args, key),
        _ => true,
    });
}

/// Picks the sources from what's installed and what the user enabled, and
/// describes the system.
fn init(args: &Value) -> Answer {
    let mut backends = distro::all_backends();
    for backend in &mut backends {
        if backend.key() == "dnf" {
            *backend = Arc::new(DnfBackend::new().with_metadata_expire_hours(number(args, "dnfHours") as u32));
        }
    }
    retain_enabled(&mut backends, args);
    let described: Vec<Value> = backends
        .iter()
        .enumerate()
        .map(|(source, b)| {
            json!({
                "source": source,
                "key": b.key(),
                "label": label(b.key()),
                "name": b.name(),
                "native": matches!(b.key(), "pacman" | "apt" | "dnf"),
                "canAddRepository": !b.repository_add_fields().is_empty(),
            })
        })
        .collect();
    *SOURCES.write().unwrap_or_else(|e| e.into_inner()) = Arc::new(backends);
    let release = std::fs::read_to_string("/etc/os-release").unwrap_or_default();
    let system = release.lines().find_map(|l| l.strip_prefix("PRETTY_NAME=")).map(|v| v.trim_matches('"')).unwrap_or("Linux");
    Ok(json!({
        "version": athena_core::VERSION,
        "system": system,
        "family": match distro::detect_family() {
            distro::DistroFamily::Arch => "arch",
            distro::DistroFamily::Fedora => "fedora",
            distro::DistroFamily::Debian => "debian",
            distro::DistroFamily::Unknown => "",
        },
        "sources": described,
        "news": arch::news_feed().map(|f| json!({ "name": f.name, "site": f.site })),
        "support": {
            "flatpak": { "installed": distro::flatpak_installed(), "canInstall": !distro::flatpak_install_commands().is_empty(), "canRemove": !distro::flatpak_remove_commands().is_empty() },
            "snap": { "installed": distro::snap_installed(), "canInstall": !distro::snap_install_commands().is_empty(), "canRemove": !distro::snap_remove_commands().is_empty() },
        },
    }))
}

pub fn call(method: &str, args: &Value) -> Answer {
    match method {
        "init" => init(args),
        "release_check" => Ok(releases::check().map(|(version, url)| json!({ "version": version, "url": url })).unwrap_or_default()),
        "polkit_agent" => Ok(json!({ "running": polkit::is_running(), "installed": polkit::installed_agent() })),

        "installed" => packages::installed(args),
        "updates" => packages::updates(args),
        "update_names" => packages::update_names(args),
        "search" => packages::search(args),
        "catalog" => packages::catalog_apps(args),
        "catalog_changed" => packages::catalog_changed(),
        "catalog_state" => packages::catalog_state(args),
        "categories" => packages::categories(),
        "groups" => packages::groups(args),
        "group" => packages::group(args),
        "image" => packages::image(args),
        "timeline" => packages::timeline(args),
        "history" => packages::history(args),

        "details" => details::details(args),
        "alternatives" => details::alternatives(args),
        "versions" => details::versions(args),
        "build_files" => details::build_files(args),

        "prepare" => transactions::prepare(args),
        "prepare_download" => transactions::download(args),
        "prepare_named" => transactions::named(args),
        "aur_ready" => transactions::aur_ready(),
        "aur_prepare" => transactions::aur_prepare(args),
        "aur_check" => transactions::aur_check(args),
        "aur_approve" => transactions::aur_approve(args),

        "repositories" => pages::repositories(args),
        "repository_enable" => pages::repository_enable(args),
        "repository_fields" => pages::repository_fields(args),
        "repository_add" => pages::repository_add(args),
        "news" => pages::news(),
        "flatpak_data" => pages::flatpak_data(args),
        "flatpak_clear" => pages::flatpak_clear(args),
        "permissions" => pages::permissions(args),
        "permission_set" => pages::permission_set(args),
        "permission_grant" => pages::permission_grant(args),
        "permission_revoke" => pages::permission_revoke(args),
        "permission_reset" => pages::permission_reset(args),
        "snap" => pages::snap(args),
        "rank_mirrors" => pages::rank_mirrors(),

        "cache_total" => tools::cache_total(),
        "cleanup_packages" => tools::cleanup_packages(args),
        "unused" => tools::unused(args),
        "user_areas" => tools::user_areas(),
        "area_files" => tools::area_files(args),
        "area_delete" => tools::area_delete(args),
        "export" => tools::export(args),
        "import" => tools::import(args),
        "backup_candidates" => tools::backup_candidates(),
        "backup_create" => tools::backup_create(args),
        "backup_preview" => tools::backup_preview(args),
        "backup_restore" => tools::backup_restore(args),
        "backup_packages" => tools::backup_packages(args),
        "snapshot_provider" => tools::snapshot_provider(),
        "snapshot_list" => tools::snapshot_list(),
        "snapshot_summary" => tools::snapshot_summary(),
        _ => Err(format!("Unknown request “{method}”")),
    }
}
