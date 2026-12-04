//! Gitignore-aware repository file walker and SHA-256 content classifier.

use ignore::WalkBuilder;
use sha2::{Digest, Sha256};
use std::fs;
use std::path::{Path, PathBuf};

const MAX_INDEX_BYTES: u64 = 1_048_576; // 1 MiB safety cap per source file

const IGNORED_DIRS: &[&str] = &[
    ".git",
    ".tokenpilot",
    "node_modules",
    "target",
    "build",
    "dist",
    "out",
    ".dart_tool",
    ".venv",
    "__pycache__",
    ".pytest_cache",
    ".svelte-kit",
];

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Language {
    Rust,
    TypeScript,
    Tsx,
    JavaScript,
    Python,
    Dart,
    GdScript,
    Svelte,
    Markdown,
    Json,
    Toml,
}

impl Language {
    pub fn as_str(&self) -> &'static str {
        match self {
            Self::Rust => "rust",
            Self::TypeScript => "typescript",
            Self::Tsx => "tsx",
            Self::JavaScript => "javascript",
            Self::Python => "python",
            Self::Dart => "dart",
            Self::GdScript => "gdscript",
            Self::Svelte => "svelte",
            Self::Markdown => "markdown",
            Self::Json => "json",
            Self::Toml => "toml",
        }
    }

    pub fn from_path(path: &Path) -> Option<Self> {
        let ext = path.extension()?.to_str()?.to_ascii_lowercase();
        match ext.as_str() {
            "rs" => Some(Self::Rust),
            "ts" | "mts" | "cts" => Some(Self::TypeScript),
            "tsx" => Some(Self::Tsx),
            "js" | "mjs" | "cjs" | "jsx" => Some(Self::JavaScript),
            "py" => Some(Self::Python),
            "dart" => Some(Self::Dart),
            "gd" => Some(Self::GdScript),
            "svelte" => Some(Self::Svelte),
            "md" => Some(Self::Markdown),
            "json" => Some(Self::Json),
            "toml" => Some(Self::Toml),
            _ => None,
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct DiscoveredFile {
    pub abs_path: PathBuf,
    pub rel_path: String,
    pub language: Language,
    pub sha256: String,
    pub size_bytes: u64,
    pub is_test_file: bool,
    pub content: String,
}

pub fn sha256_hex(bytes: &[u8]) -> String {
    let mut hasher = Sha256::new();
    hasher.update(bytes);
    format!("{:x}", hasher.finalize())
}

pub fn is_test_path(rel_path: &str) -> bool {
    let lower = rel_path.to_ascii_lowercase();
    lower.contains("/tests/")
        || lower.contains("/test/")
        || lower.starts_with("tests/")
        || lower.starts_with("test/")
        || lower.ends_with("_test.rs")
        || lower.ends_with("_test.dart")
        || lower.ends_with(".test.ts")
        || lower.ends_with(".spec.ts")
        || lower.ends_with("_test.gd")
        || lower.starts_with("test_")
        || lower.contains("/test_")
}

fn has_ignored_component(rel_path: &Path) -> bool {
    rel_path.components().any(|c| {
        let s = c.as_os_str().to_string_lossy();
        IGNORED_DIRS.iter().any(|ignored| s == *ignored)
    })
}

/// Walk `workspace_root` respecting `.gitignore` and excluding generated/binary paths.
pub fn walk_workspace(workspace_root: &Path) -> Result<Vec<DiscoveredFile>, std::io::Error> {
    let canonical_root = workspace_root.canonicalize()?;
    let mut files = Vec::new();

    let walker = WalkBuilder::new(&canonical_root)
        .hidden(false)
        .git_ignore(true)
        .require_git(false)
        .git_global(false)
        .git_exclude(true)
        .filter_entry(|entry| {
            if entry.depth() == 0 {
                return true;
            }
            let name = entry.file_name().to_string_lossy();
            !IGNORED_DIRS.iter().any(|d| name == *d)
        })
        .build();

    for entry_res in walker {
        let entry = match entry_res {
            Ok(e) => e,
            Err(_) => continue,
        };
        if !entry.file_type().is_some_and(|ft| ft.is_file()) {
            continue;
        }
        let abs = entry.path().to_path_buf();
        let rel = match abs.strip_prefix(&canonical_root) {
            Ok(r) => r,
            Err(_) => continue,
        };
        if has_ignored_component(rel) {
            continue;
        }
        let Some(language) = Language::from_path(rel) else {
            continue;
        };
        let Ok(meta) = fs::metadata(&abs) else {
            continue;
        };
        if meta.len() > MAX_INDEX_BYTES {
            continue;
        }
        let Ok(bytes) = fs::read(&abs) else {
            continue;
        };
        if bytes.contains(&0) {
            continue; // skip binary payload
        }
        let Ok(content) = String::from_utf8(bytes.clone()) else {
            continue;
        };
        let rel_posix = rel.to_string_lossy().replace('\\', "/");
        files.push(DiscoveredFile {
            abs_path: abs,
            is_test_file: is_test_path(&rel_posix),
            rel_path: rel_posix,
            language,
            sha256: sha256_hex(&bytes),
            size_bytes: meta.len(),
            content,
        });
    }

    files.sort_by(|a, b| a.rel_path.cmp(&b.rel_path));
    Ok(files)
}
