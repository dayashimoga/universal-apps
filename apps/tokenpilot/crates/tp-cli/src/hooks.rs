//! Git hook installer/uninstaller (`post-commit`, `post-checkout`) for automatic index freshness.

use serde::Serialize;
use std::fs;
use std::path::{Path, PathBuf};

const MARKER_START: &str = "# >>> tokenpilot-hook >>>";
const MARKER_END: &str = "# <<< tokenpilot-hook <<<";
const HOOK_NAMES: [&str; 2] = ["post-commit", "post-checkout"];

#[derive(Debug, Clone, Serialize, PartialEq, Eq)]
pub struct HookStatusReport {
    pub git_hooks_dir: String,
    pub post_commit_installed: bool,
    pub post_checkout_installed: bool,
    pub hooks_modified: Vec<String>,
}

/// Resolve `.git/hooks` supporting both standard `.git/` directories and `.git` gitdir files.
pub fn resolve_git_hooks_dir(workspace_root: &Path) -> Result<PathBuf, String> {
    let mut cur = Some(workspace_root);
    while let Some(dir) = cur {
        let dot_git = dir.join(".git");
        if dot_git.is_dir() {
            return Ok(dot_git.join("hooks"));
        }
        if dot_git.is_file() {
            let content = fs::read_to_string(&dot_git)
                .map_err(|e| format!("failed to read {}: {e}", dot_git.display()))?;
            if let Some(rest) = content.trim().strip_prefix("gitdir:") {
                let raw = PathBuf::from(rest.trim());
                let resolved = if raw.is_absolute() {
                    raw
                } else {
                    dir.join(raw)
                };
                return Ok(resolved.join("hooks"));
            }
        }
        cur = dir.parent();
    }
    Err(format!(
        "no .git directory found at or above {}",
        workspace_root.display()
    ))
}

fn hook_block(workspace_root: &Path, binary_hint: &str) -> String {
    let ws_escaped = workspace_root
        .to_string_lossy()
        .replace('\\', "/")
        .replace('"', "\\\"");
    format!(
        "{MARKER_START}\nif command -v {binary_hint} >/dev/null 2>&1; then\n  {binary_hint} index --workspace \"{ws_escaped}\" >/dev/null 2>&1 || true\nfi\n{MARKER_END}\n"
    )
}

fn strip_tokenpilot_block(existing: &str) -> String {
    let Some(start_idx) = existing.find(MARKER_START) else {
        return existing.to_string();
    };
    let after_start = &existing[start_idx..];
    let end_rel = after_start
        .find(MARKER_END)
        .map(|pos| pos + MARKER_END.len())
        .unwrap_or(after_start.len());
    let mut out = String::with_capacity(existing.len());
    out.push_str(existing[..start_idx].trim_end_matches('\n'));
    let tail = existing[start_idx + end_rel..].trim_start_matches(['\r', '\n']);
    if !out.is_empty() && !tail.is_empty() {
        out.push('\n');
    }
    out.push_str(tail);
    if !out.is_empty() && !out.ends_with('\n') {
        out.push('\n');
    }
    out
}

#[cfg(unix)]
fn mark_executable(path: &Path) -> Result<(), String> {
    use std::os::unix::fs::PermissionsExt;
    let mut perms = fs::metadata(path)
        .map_err(|e| format!("stat hook failed: {e}"))?
        .permissions();
    perms.set_mode(0o755);
    fs::set_permissions(path, perms).map_err(|e| format!("chmod hook failed: {e}"))
}

#[cfg(not(unix))]
fn mark_executable(_path: &Path) -> Result<(), String> {
    Ok(())
}

pub fn install_git_hooks(workspace_root: &Path, binary_hint: &str) -> Result<HookStatusReport, String> {
    let hooks_dir = resolve_git_hooks_dir(workspace_root)?;
    fs::create_dir_all(&hooks_dir)
        .map_err(|e| format!("failed to create {}: {e}", hooks_dir.display()))?;

    let block = hook_block(workspace_root, binary_hint);
    let mut modified = Vec::new();
    for name in HOOK_NAMES {
        let hook_path = hooks_dir.join(name);
        let existing = fs::read_to_string(&hook_path).unwrap_or_default();
        let cleaned = strip_tokenpilot_block(&existing);
        let mut next = if cleaned.trim().is_empty() {
            "#!/usr/bin/env sh\n".to_string()
        } else {
            cleaned
        };
        if !next.ends_with('\n') {
            next.push('\n');
        }
        next.push_str(&block);
        if next != existing {
            fs::write(&hook_path, next)
                .map_err(|e| format!("failed to write {}: {e}", hook_path.display()))?;
            mark_executable(&hook_path)?;
            modified.push(name.to_string());
        }
    }
    Ok(HookStatusReport {
        git_hooks_dir: hooks_dir.to_string_lossy().into_owned(),
        post_commit_installed: true,
        post_checkout_installed: true,
        hooks_modified: modified,
    })
}

pub fn uninstall_git_hooks(workspace_root: &Path) -> Result<HookStatusReport, String> {
    let hooks_dir = resolve_git_hooks_dir(workspace_root)?;
    let mut modified = Vec::new();
    for name in HOOK_NAMES {
        let hook_path = hooks_dir.join(name);
        if !hook_path.is_file() {
            continue;
        }
        let existing = fs::read_to_string(&hook_path)
            .map_err(|e| format!("failed to read {}: {e}", hook_path.display()))?;
        if existing.contains(MARKER_START) {
            let cleaned = strip_tokenpilot_block(&existing);
            if cleaned.trim() == "#!/usr/bin/env sh" || cleaned.trim().is_empty() {
                fs::remove_file(&hook_path)
                    .map_err(|e| format!("failed to remove {}: {e}", hook_path.display()))?;
            } else {
                fs::write(&hook_path, cleaned)
                    .map_err(|e| format!("failed to update {}: {e}", hook_path.display()))?;
            }
            modified.push(name.to_string());
        }
    }
    Ok(HookStatusReport {
        git_hooks_dir: hooks_dir.to_string_lossy().into_owned(),
        post_commit_installed: false,
        post_checkout_installed: false,
        hooks_modified: modified,
    })
}

pub fn git_hooks_status(workspace_root: &Path) -> Result<HookStatusReport, String> {
    let hooks_dir = resolve_git_hooks_dir(workspace_root)?;
    let has_marker = |name: &str| -> bool {
        fs::read_to_string(hooks_dir.join(name))
            .map(|c| c.contains(MARKER_START))
            .unwrap_or(false)
    };
    Ok(HookStatusReport {
        git_hooks_dir: hooks_dir.to_string_lossy().into_owned(),
        post_commit_installed: has_marker("post-commit"),
        post_checkout_installed: has_marker("post-checkout"),
        hooks_modified: Vec::new(),
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    use tempfile::TempDir;

    #[test]
    fn install_status_preserve_user_hook_and_uninstall_work() {
        let dir = TempDir::new().expect("tempdir");
        fs::create_dir_all(dir.path().join(".git/hooks")).unwrap();
        let existing_hook = dir.path().join(".git/hooks/post-commit");
        fs::write(&existing_hook, "#!/usr/bin/env sh\necho custom-hook\n").unwrap();

        let installed = install_git_hooks(dir.path(), "tokenpilot").expect("install");
        assert!(installed.post_commit_installed && installed.post_checkout_installed);
        assert_eq!(installed.hooks_modified.len(), 2);

        let body = fs::read_to_string(&existing_hook).unwrap();
        assert!(body.contains("echo custom-hook"));
        assert!(body.contains(MARKER_START));

        // Idempotent reinstall modifies zero hooks
        let again = install_git_hooks(dir.path(), "tokenpilot").expect("reinstall");
        assert!(again.hooks_modified.is_empty());

        let status = git_hooks_status(dir.path()).expect("status");
        assert!(status.post_commit_installed && status.post_checkout_installed);

        let removed = uninstall_git_hooks(dir.path()).expect("uninstall");
        assert_eq!(removed.hooks_modified.len(), 2);
        assert!(existing_hook.exists());
        assert!(fs::read_to_string(&existing_hook).unwrap().contains("echo custom-hook"));
        assert!(!dir.path().join(".git/hooks/post-checkout").exists());
    }

    #[test]
    fn resolves_gitdir_file_and_errors_without_git() {
        let dir = TempDir::new().expect("tempdir");
        let worktree = dir.path().join("wt");
        let actual_git = dir.path().join("actual_git");
        fs::create_dir_all(&worktree).unwrap();
        fs::create_dir_all(actual_git.join("hooks")).unwrap();
        fs::write(worktree.join(".git"), "gitdir: ../actual_git\n").unwrap();

        let resolved = resolve_git_hooks_dir(&worktree).expect("gitdir ok");
        assert!(resolved.ends_with("hooks"));

        let orphan = TempDir::new().expect("orphan");
        assert!(resolve_git_hooks_dir(orphan.path()).is_err());
    }
}
