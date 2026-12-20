class_name ADSaveStore
extends RefCounted
## Tamper-evident JSON save envelope verified with SHA-256 checksum.

const SCHEMA_VERSION: int = 1
const DEFAULT_SAVE_PATH: String = "user://aether_drift_save.json"


static func compute_sha256(text: String) -> String:
	var ctx: HashingContext = HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(text.to_utf8_buffer())
	return ctx.finish().hex_encode()


static func save_data(data: Dictionary, path: String = DEFAULT_SAVE_PATH) -> Dictionary:
	var payload_json: String = JSON.stringify(data, "", true)
	var envelope: Dictionary = {
		"schema_version": SCHEMA_VERSION,
		"payload": payload_json,
		"sha256": compute_sha256(payload_json),
	}
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return {"ok": false, "error": "open_write_failed", "path": path}
	file.store_string(JSON.stringify(envelope, "  "))
	file.close()
	return {"ok": true, "path": path, "sha256": envelope["sha256"]}


static func load_data(path: String = DEFAULT_SAVE_PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": false, "error": "not_found", "path": path}
	var raw: String = FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return {"ok": false, "error": "invalid_json"}
	var env: Dictionary = parsed
	var payload_json: String = str(env.get("payload", ""))
	var stored_hash: String = str(env.get("sha256", ""))
	if stored_hash == "" or compute_sha256(payload_json) != stored_hash:
		return {"ok": false, "error": "checksum_mismatch"}
	var decoded_payload: Variant = JSON.parse_string(payload_json)
	if not (decoded_payload is Dictionary):
		return {"ok": false, "error": "invalid_payload"}
	return {
		"ok": true,
		"schema_version": int(env.get("schema_version", SCHEMA_VERSION)),
		"data": decoded_payload,
	}
