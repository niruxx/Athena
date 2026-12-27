//! Repositories, Flatpak permissions and data, snaps, news and mirrors.
use athena_core::{OperationResult, arch, backends::FlatpakBackend as Flatpak, source_tools};
use serde_json::{Value, json};

use crate::args::{flag, text};
use crate::details::broad;
use crate::service::{Answer, sources};
use crate::transactions::plan;

fn done(result: OperationResult) -> Answer {
    if result.success { Ok(Value::Null) } else { Err(result.output.trim().to_owned()) }
}

pub fn repositories(args: &Value) -> Answer {
    let (all, source) = sources(args)?;
    Ok(all[source]
        .list_repositories()
        .into_iter()
        .map(|r| json!({ "id": r.id, "name": r.name, "url": r.url, "enabled": r.enabled }))
        .collect::<Vec<_>>()
        .into())
}
pub fn repository_enable(args: &Value) -> Answer {
    let (all, source) = sources(args)?;
    done(all[source].set_repository_enabled(&text(args, "id"), flag(args, "enabled")))
}
pub fn repository_fields(args: &Value) -> Answer {
    let (all, source) = sources(args)?;
    Ok(all[source]
        .repository_add_fields()
        .into_iter()
        .map(|f| json!({ "key": f.key, "label": f.label, "placeholder": f.placeholder, "required": f.required }))
        .collect::<Vec<_>>()
        .into())
}
pub fn repository_add(args: &Value) -> Answer {
    let (all, source) = sources(args)?;
    let values: Vec<(String, String)> =
        args["values"].as_object().into_iter().flatten().map(|(k, v)| (k.clone(), v.as_str().unwrap_or_default().to_owned())).collect();
    done(all[source].add_repository(&values))
}

/// "Tue, 04 Nov 2026 10:00:00 +0000" → "04 Nov 2026"; other formats pass through.
fn short_date(date: &str) -> String {
    let parts: Vec<_> = date.split_whitespace().collect();
    if parts.len() >= 4 && parts[0].ends_with(',') {
        parts[1..4].join(" ")
    } else {
        date.split('T').next().unwrap_or(date).to_owned()
    }
}

pub fn news() -> Answer {
    let feed = arch::news_feed().ok_or("Your distribution has no known news feed.")?;
    Ok(arch::fetch_news(&feed)?
        .into_iter()
        .map(|n| json!({ "id": n.id, "title": n.title, "url": n.url, "date": short_date(&n.date), "text": n.description.trim() }))
        .collect::<Vec<_>>()
        .into())
}

/// Every Flatpak app and leftover, or one `app`.
pub fn flatpak_data(args: &Value) -> Answer {
    let app = text(args, "app");
    let data = if app.is_empty() { source_tools::flatpak_data() } else { vec![source_tools::flatpak_data_for(&app)?] };
    let catalog = athena_core::catalog::current();
    Ok(data
        .into_iter()
        .map(|d| {
            let entry = catalog.find(&d.app);
            json!({
                "name": d.app,
                "title": entry.map(|a| a.name.as_str()).unwrap_or(&d.app),
                "icon": entry.map(|a| a.icon.as_str()).unwrap_or_default(),
                "path": d.path,
                "bytes": d.bytes,
                "size": athena_core::backends::human_size(d.bytes),
                "installed": d.installed,
                "hasData": d.has_data,
                "hasOverride": d.has_override,
            })
        })
        .collect::<Vec<_>>()
        .into())
}
pub fn flatpak_clear(args: &Value) -> Answer {
    source_tools::clear_flatpak_data(&text(args, "app"), flag(args, "leftovers")).map(|()| Value::Null)
}

pub fn permissions(args: &Value) -> Answer {
    let p = Flatpak::try_permissions(&text(args, "app"))?;
    let list = |values: std::collections::HashSet<String>| {
        let mut values: Vec<_> = values.into_iter().collect();
        values.sort();
        values
    };
    let resource = |kind: &'static str| move |value: String| json!({ "kind": kind, "broad": broad(value.trim_end_matches(":ro")), "value": value });
    let resources: Vec<Value> = (p.filesystems.into_iter().map(resource("filesystem")))
        .chain(p.session_bus_talk.into_iter().map(resource("session talk")))
        .chain(p.session_bus_own.into_iter().map(resource("session own")))
        .chain(p.system_bus_talk.into_iter().map(resource("system talk")))
        .chain(p.system_bus_own.into_iter().map(resource("system own")))
        .chain(p.env_vars.into_iter().map(|(k, v)| resource("environment")(format!("{k}={v}"))))
        .collect();
    Ok(json!({ "shared": list(p.shared), "sockets": list(p.sockets), "devices": list(p.devices), "features": list(p.features), "resources": resources }))
}
pub fn permission_set(args: &Value) -> Answer {
    let (app, key, enabled) = (text(args, "app"), text(args, "key"), flag(args, "enabled"));
    done(match text(args, "kind").as_str() {
        "shared" => Flatpak::set_shared(&app, &key, enabled),
        "sockets" => Flatpak::set_socket(&app, &key, enabled),
        "devices" => Flatpak::set_device(&app, &key, enabled),
        "features" => Flatpak::set_feature(&app, &key, enabled),
        _ => return Err("Unknown permission.".into()),
    })
}
pub fn permission_grant(args: &Value) -> Answer {
    let (app, value) = (text(args, "app"), text(args, "value").trim().to_owned());
    if value.is_empty() {
        return Err("Enter a permission value.".into());
    }
    let kind = text(args, "kind");
    done(match kind.as_str() {
        "filesystem" => Flatpak::add_filesystem(&app, &value),
        "environment" => {
            let (key, value) = value.split_once('=').ok_or("Use KEY=value for an environment variable.")?;
            Flatpak::set_env(&app, key, value)
        }
        _ => {
            let (bus, mode) = kind.split_once(' ').ok_or("Unknown permission.")?;
            Flatpak::grant_dbus_name(&app, bus, mode, &value)
        }
    })
}
pub fn permission_revoke(args: &Value) -> Answer {
    let (app, value, kind) = (text(args, "app"), text(args, "value"), text(args, "kind"));
    done(match kind.as_str() {
        "filesystem" => Flatpak::remove_filesystem(&app, &value),
        "environment" => Flatpak::unset_env(&app, value.split('=').next().unwrap_or(&value)),
        _ => {
            let (bus, mode) = kind.split_once(' ').ok_or("Unknown permission.")?;
            Flatpak::revoke_dbus_name(&app, bus, mode, &value)
        }
    })
}
pub fn permission_reset(args: &Value) -> Answer {
    done(Flatpak::reset_overrides(&text(args, "app")))
}

pub fn snap(args: &Value) -> Answer {
    let name = text(args, "name");
    let info = source_tools::snap_info(&name);
    let field = |key: &str| info.lines().find_map(|l| l.strip_prefix(key)).map(|v| v.trim().to_owned()).unwrap_or_default();
    let word = |key: &str| field(key).split_whitespace().next().unwrap_or_default().to_owned();
    let classic = info.lines().any(|l| l.contains("classic") && (l.contains("confinement:") || l.starts_with("installed:")));
    let connections: Vec<Value> = source_tools::snap_connections(&name)
        .into_iter()
        .map(|c| json!({ "interface": c.interface, "plug": c.plug, "slot": c.slot, "connected": c.slot != "-" && c.plug != "-" }))
        .collect();
    Ok(json!({
        "summary": field("summary:"),
        "version": word("installed:"),
        "channel": word("tracking:"),
        "publisher": word("publisher:"),
        "classic": classic,
        "info": info,
        "connections": connections,
    }))
}

/// Ranks into a preview file; the plan backs up the current list and saves it.
pub fn rank_mirrors() -> Answer {
    let stamp = std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).unwrap_or_default().as_nanos();
    let folder = crate::tools::cache_dir();
    std::fs::create_dir_all(&folder).map_err(|e| e.to_string())?;
    let path = folder.join(format!("mirrors-{stamp}.list"));
    let preview = arch::rank_mirrors(&path)?;
    let mut answer = plan(arch::mirror_save_commands(&path));
    answer["preview"] = json!(preview);
    Ok(answer)
}

#[cfg(test)]
mod tests {
    use super::short_date;
    #[test]
    fn dates() {
        assert_eq!(short_date("Tue, 04 Nov 2026 10:00:00 +0000"), "04 Nov 2026");
        assert_eq!(short_date("2026-11-04T10:00:00Z"), "2026-11-04");
    }
}
