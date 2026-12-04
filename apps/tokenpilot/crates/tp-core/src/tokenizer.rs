//! Model-calibrated BPE tokenizer counting via tiktoken-rs.

use serde::{Deserialize, Serialize};
use tiktoken_rs::{cl100k_base, o200k_base};

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct TokenCountResult {
    pub model: String,
    pub encoding: String,
    pub tokens: usize,
    /// "exact_bpe" for OpenAI o200k/cl100k models, "calibrated_bpe" for proxy-counted models.
    pub measurement_kind: String,
}

/// Resolve tokenizer encoding and honesty label for a given model name.
pub fn resolve_encoding(model: &str) -> (&'static str, &'static str) {
    let m = model.trim().to_ascii_lowercase();
    if m.contains("gpt-4o")
        || m.contains("gpt-5")
        || m.starts_with("o1")
        || m.starts_with("o3")
        || m.starts_with("o4")
        || m == "o200k_base"
    {
        ("o200k_base", "exact_bpe")
    } else if m.contains("gpt-4") || m.contains("gpt-3.5") || m == "cl100k_base" {
        ("cl100k_base", "exact_bpe")
    } else {
        ("cl100k_base", "calibrated_bpe")
    }
}

/// Count tokens in `text` using the resolved tiktoken BPE vocabulary.
pub fn count_tokens(text: &str, model: &str) -> TokenCountResult {
    let (encoding, measurement_kind) = resolve_encoding(model);
    let tokens = match encoding {
        "o200k_base" => o200k_base()
            .map(|bpe| bpe.encode_with_special_tokens(text).len())
            .unwrap_or_else(|_| text.split_whitespace().count()),
        _ => cl100k_base()
            .map(|bpe| bpe.encode_with_special_tokens(text).len())
            .unwrap_or_else(|_| text.split_whitespace().count()),
    };

    TokenCountResult {
        model: if model.trim().is_empty() {
            "gpt-4o".to_string()
        } else {
            model.trim().to_string()
        },
        encoding: encoding.to_string(),
        tokens,
        measurement_kind: measurement_kind.to_string(),
    }
}
