class_name OFSaveStore
extends RefCounted
## SHA-256 tamper-evident JSON persistence envelope for Orbital Foundry progress.

const DEFAULT_PATH := "user://orbital_foundry_save.json"


static func save_state(state: Dictionary, path: String = DEFAULT_PATH) -> Dictionary:
	var payload_json: String = JSON.stringify(state)
	var envelope := {
		"schema": "orbital-foundry-save-v1",
		"sha256": _sha256_hex(payload_json),
		"payload": payload_json,
	}
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return {"ok": false, "error": "open_write_failed"}
	f.store_string(JSON.stringify(envelope))
	f.close()
	return {"ok": true, "error": ""}


static func load_state(path: String = DEFAULT_PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": false, "error": "not_found", "state": {}}
	var raw: String = FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return {"ok": false, "error": "corrupt_envelope", "state": {}}
	var env: Dictionary = parsed
	if str(env.get("schema", "")) != "orbital-foundry-save-v1":
		return {"ok": false, "error": "invalid_schema", "state": {}}
	var payload_json: String = str(env.get("payload", ""))
	var stored_hash: String = str(env.get("sha256", ""))
	if _sha256_hex(payload_json) != stored_hash:
		return {"ok": false, "error": "tamper_detected", "state": {}}
	var state: Variant = JSON.parse_string(payload_json)
	if not (state is Dictionary):
		return {"ok": false, "error": "corrupt_payload", "state": {}}
	return {"ok": true, "error": "", "state": state}


static func _sha256_hex(text: String) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(text.to_utf8_buffer())
	return ctx.finish().hex_encode()
