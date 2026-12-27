//! Cleanup, backups, package lists and snapshots.
use std::path::{Path, PathBuf};
use std::sync::{LazyLock, Mutex};

use athena_core::{backup, cleanup, process, snapshots, transfer};
use serde_json::{Value, json};

use crate::args::{flag, number, strings, text};
use crate::plans::{self, Plan};
use crate::service::{Answer, all, sources};
use crate::transactions::{plan, shown};

pub fn cache_dir() -> PathBuf {
    std::env::var_os("XDG_CACHE_HOME")
        .map(PathBuf::from)
        .filter(|p| p.is_absolute())
        .unwrap_or_else(|| PathBuf::from(std::env::var_os("HOME").unwrap_or_default()).join(".cache"))
        .join("athena")
}

pub fn cache_total() -> Answer {
    let (bytes, errors) = all()
        .iter()
        .filter_map(|b| cleanup::cache(b.key()))
        .fold((0u64, 0usize), |(bytes, errors), (area, _)| (bytes + area.bytes(), errors + area.errors));
    Ok(json!({ "bytes": bytes, "size": cleanup::size(bytes), "errors": errors }))
}
/// One source's package cache, or null when it has none to clean.
pub fn cleanup_packages(args: &Value) -> Answer {
    let (all, source) = sources(args)?;
    let Some((area, commands)) = cleanup::cache(all[source].key()) else { return Ok(Value::Null) };
    let mut answer = plan(commands);
    answer["bytes"] = json!(area.bytes());
    answer["size"] = json!(cleanup::size(area.bytes()));
    answer["errors"] = json!(area.errors);
    Ok(answer)
}
pub fn unused(args: &Value) -> Answer {
    let (all, source) = sources(args)?;
    let key = all[source].key();
    let preview = cleanup::unused_preview(key);
    let changes = cleanup::unused_changes(key, &preview);
    let mut answer = plan(all[source].clean_unused_commands());
    answer["preview"] = json!(preview);
    // Null when the preview has to speak for itself.
    answer["changes"] = json!(changes.map(|list| list.iter().map(|c| shown(c, false)).collect::<Vec<_>>()));
    Ok(answer)
}
pub fn user_areas() -> Answer {
    Ok(cleanup::user_areas()?
        .into_iter()
        .map(|area| {
            json!({
                "title": area.title,
                "count": area.files.len(),
                "size": cleanup::size(area.bytes()),
                "errors": area.errors,
                "caution": area.caution,
                "token": plans::keep(Plan::Files(area)),
            })
        })
        .collect::<Vec<_>>()
        .into())
}
pub fn area_files(args: &Value) -> Answer {
    let Some(Plan::Files(area)) = plans::get(number(args, "token")) else {
        return Err("This list expired. Reload the page.".into());
    };
    Ok(area.files.iter().map(|f| json!(format!("{}  {}", cleanup::size(f.bytes), f.path.display()))).collect::<Vec<_>>().into())
}
/// Deletes exactly the listed files; ones changed since are refused.
pub fn area_delete(args: &Value) -> Answer {
    let Some(Plan::Files(area)) = plans::take(number(args, "token")) else {
        return Err("This list expired. Reload the page.".into());
    };
    Ok(cleanup::delete(&area)?.into())
}

pub fn export(args: &Value) -> Answer {
    let list = transfer::Manifest::collect(&all())?.json()?;
    std::fs::write(text(args, "path"), list).map_err(|e| e.to_string())?;
    Ok(Value::Null)
}
fn missing(manifest: &transfer::Manifest) -> Value {
    let all = all();
    manifest
        .missing(&all)
        .into_iter()
        .map(|(p, source)| {
            json!({
                "sourceKey": p.source,
                "source": source,
                "name": p.name,
                "repository": p.repository,
                "installRef": p.reference,
            })
        })
        .collect::<Vec<_>>()
        .into()
}
pub fn import(args: &Value) -> Answer {
    let path = text(args, "path");
    if std::fs::metadata(&path).map_err(|e| e.to_string())?.len() > 16 * 1024 * 1024 {
        return Err("Package list is too large".into());
    }
    Ok(missing(&transfer::Manifest::parse(&std::fs::read_to_string(path).map_err(|e| e.to_string())?)?))
}

pub fn backup_candidates() -> Answer {
    Ok(backup::candidates(&cleanup::home()?)?.into_iter().map(|p| json!(p.to_string_lossy())).collect::<Vec<_>>().into())
}
/// `paths` under the home directory, `destination`, `compressed`. A plain
/// copy goes in a new timestamped folder inside `destination`.
pub fn backup_create(args: &Value) -> Answer {
    let selected: Vec<PathBuf> = strings(&args["paths"]).into_iter().map(PathBuf::from).collect();
    if selected.is_empty() {
        return Err("Select files or folders first.".into());
    }
    let compressed = flag(args, "compressed");
    let mut destination = PathBuf::from(text(args, "destination"));
    if !compressed {
        let stamp = std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).unwrap_or_default().as_secs();
        destination.push(format!("athena-backup-{stamp}"));
    }
    let packages = transfer::Manifest::collect(&all())?;
    let index = backup::create(&cleanup::home()?, &selected, &destination, compressed, packages)?;
    Ok(json!({ "path": destination, "skipped": index.skipped.len() }))
}
pub fn backup_preview(args: &Value) -> Answer {
    let path = PathBuf::from(text(args, "path"));
    let preview = backup::preview(&path, &cleanup::home()?)?;
    let answer = json!({
        "files": preview.entries.iter().map(|e| json!(format!("{} {} ({})", if e.overwrite { "REPLACE" } else { "CREATE" }, e.path.display(), cleanup::size(e.bytes)))).collect::<Vec<_>>(),
        "replaced": preview.entries.iter().filter(|e| e.overwrite).count(),
        "packages": preview.index.packages.packages.len(),
        "skipped": preview.index.skipped,
    });
    let token = plans::keep(Plan::Restore(path, preview));
    Ok(json!({ "token": token, "preview": answer }))
}
pub fn backup_restore(args: &Value) -> Answer {
    let Some(Plan::Restore(path, preview)) = plans::take(number(args, "token")) else {
        return Err("This preview expired. Open the backup again.".into());
    };
    Ok(backup::restore(&path, &cleanup::home()?, &preview)?.into())
}
pub fn backup_packages(args: &Value) -> Answer {
    let preview = backup::preview(Path::new(&text(args, "path")), &cleanup::home()?)?;
    Ok(missing(&preview.index.packages))
}

pub fn snapshot_provider() -> Answer {
    Ok(snapshots::Provider::detect().map(|p| json!(p.name())).unwrap_or_default())
}
/// The last listing, for Home: listing Timeshift needs a password, so Home
/// never does it on its own.
pub fn snapshot_summary() -> Answer {
    static ONE: LazyLock<Mutex<()>> = LazyLock::new(Mutex::default);
    let _one = ONE.lock();
    Ok(snapshots::summary().into())
}
pub fn snapshot_list() -> Answer {
    let provider = snapshots::Provider::detect().ok_or("Install and configure Snapper or Timeshift.")?;
    let out = process::run_sequence(&[provider.list_command()], process::LONG);
    if !out.success() {
        return Err(format!("Could not list snapshots. Check the tool's configuration and permissions.\n{}", out.combined().trim()));
    }
    snapshots::record_listing(provider, &out.stdout);
    Ok(snapshots::parse_listing(provider, &out.stdout)
        .into_iter()
        .map(|s| json!({ "id": s.id, "date": s.date, "description": s.description }))
        .collect::<Vec<_>>()
        .into())
}
