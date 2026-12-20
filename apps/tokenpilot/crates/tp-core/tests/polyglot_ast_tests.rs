//! Polyglot Tree-sitter AST integration tests for real Dart (Chrono) & GDScript (Road Rush) fixtures.

use std::fs;
use tempfile::TempDir;
use tp_core::parser::parse_source;
use tp_core::store::IndexStore;
use tp_core::walker::Language;

#[test]
fn parses_real_chrono_dart_fixture_and_mixin_export() {
    let fixture = include_str!("fixtures/chrono_ffi_native.dart");
    let parsed = parse_source(&Language::Dart, fixture);

    let has_class = parsed
        .symbols
        .iter()
        .any(|s| s.kind == "class" && s.name == "ChronoNativeBridge");
    assert!(
        has_class,
        "Expected ChronoNativeBridge class; got: {:?}",
        parsed.symbols
    );

    let has_method = parsed
        .symbols
        .iter()
        .any(|s| s.kind == "function" && s.name == "evalJsonIfAvailable");
    assert!(
        has_method,
        "Expected evalJsonIfAvailable method; got: {:?}",
        parsed.symbols
    );

    let has_dart_import = parsed
        .edges
        .iter()
        .any(|e| e.edge_kind == "imports" && e.target.contains("dart:convert"));
    assert!(
        has_dart_import,
        "Expected dart:convert import edge; got: {:?}",
        parsed.edges
    );

    let synthetic = r#"
import 'package:meta/meta.dart';
export 'src/models.dart';

mixin TimestampMixin {
  void markUpdated() {}
}

enum SyncState { idle, syncing }
"#;
    let syn_parsed = parse_source(&Language::Dart, synthetic);
    assert!(syn_parsed
        .symbols
        .iter()
        .any(|s| s.kind == "mixin" && s.name == "TimestampMixin"));
    assert!(syn_parsed
        .symbols
        .iter()
        .any(|s| s.kind == "enum" && s.name == "SyncState"));
    assert!(syn_parsed
        .edges
        .iter()
        .any(|e| e.edge_kind == "imports" && e.target == "src/models.dart"));
    assert!(syn_parsed
        .edges
        .iter()
        .any(|e| e.edge_kind == "imports" && e.target == "package:meta/meta.dart"));
}

#[test]
fn parses_real_road_rush_gdscript_fixtures_signals_and_preloads() {
    let hud_src = include_str!("fixtures/hud_controller.gd");
    let hud = parse_source(&Language::GdScript, hud_src);

    assert!(
        hud.symbols
            .iter()
            .any(|s| s.kind == "class" && s.name == "RRHudController"),
        "Expected RRHudController class; got: {:?}",
        hud.symbols
    );
    assert!(
        hud.symbols
            .iter()
            .any(|s| s.kind == "signal" && s.name == "start_requested"),
        "Expected start_requested signal; got: {:?}",
        hud.symbols
    );
    assert!(
        hud.symbols
            .iter()
            .any(|s| s.kind == "function" && s.name == "trigger_popup"),
        "Expected trigger_popup function; got: {:?}",
        hud.symbols
    );
    assert!(
        hud.edges
            .iter()
            .any(|e| e.edge_kind == "imports" && e.target == "CanvasLayer"),
        "Expected extends CanvasLayer import edge; got: {:?}",
        hud.edges
    );

    let bridge_src = include_str!("fixtures/renderer_bridge_3d.gd");
    let bridge = parse_source(&Language::GdScript, bridge_src);
    assert!(
        bridge.edges.iter().any(|e| {
            e.edge_kind == "imports" && e.target == "res://src/render/shaders/wet_asphalt.gdshader"
        }),
        "Expected preload shader import edge; got: {:?}",
        bridge.edges
    );

    let synthetic = r#"
class_name TestSample
extends Node
signal hit_detected
var dyn = load("res://src/dynamic.gd")
func test_hit_emitted():
	emit_signal("hit_detected")
"#;
    let syn = parse_source(&Language::GdScript, synthetic);
    assert!(syn
        .symbols
        .iter()
        .any(|s| s.kind == "test" && s.name == "test_hit_emitted"));
    assert!(syn
        .edges
        .iter()
        .any(|e| e.edge_kind == "imports" && e.target == "res://src/dynamic.gd"));
}

#[test]
fn indexes_dart_and_gdscript_into_sqlite_fts5_and_graph() {
    let dir = TempDir::new().expect("tempdir");
    let root = dir.path();
    fs::create_dir_all(root.join("lib")).unwrap();
    fs::create_dir_all(root.join("src")).unwrap();
    fs::write(
        root.join("lib/chrono_ffi_native.dart"),
        include_str!("fixtures/chrono_ffi_native.dart"),
    )
    .unwrap();
    fs::write(
        root.join("src/hud_controller.gd"),
        include_str!("fixtures/hud_controller.gd"),
    )
    .unwrap();
    fs::write(
        root.join("src/renderer_bridge_3d.gd"),
        include_str!("fixtures/renderer_bridge_3d.gd"),
    )
    .unwrap();

    let mut store = IndexStore::open(IndexStore::default_db_path(root)).expect("open store");
    let stats = store.index_workspace(root).expect("index workspace");
    assert!(stats.files_indexed >= 3);
    assert!(stats.symbols_total >= 5);
    assert!(stats.edges_total >= 3);

    let dart_hits = store
        .search_fts("ChronoNativeBridge", 5)
        .expect("search dart");
    assert!(
        dart_hits.iter().any(|h| h.name == "ChronoNativeBridge"),
        "FTS5 should return ChronoNativeBridge"
    );
    let gd_hits = store
        .search_fts("start_requested", 5)
        .expect("search gd signal");
    assert!(
        gd_hits.iter().any(|h| h.name == "start_requested"),
        "FTS5 should return start_requested signal"
    );
}
