class_name RRSaveStore
extends RefCounted

const SCHEMA_VERSION: int = 1


static func compute_checksum(payload_json: String) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(payload_json.to_utf8_buffer())
	return ctx.finish().hex_encode()


static func encode_envelope(payload: Dictionary) -> String:
	var cloned := payload.duplicate(true)
	cloned["schema_version"] = SCHEMA_VERSION
	var body := JSON.stringify(cloned)
	var envelope := {
		"payload": body,
		"sha256": compute_checksum(body),
	}
	return JSON.stringify(envelope)


static func decode_envelope(raw_text: String) -> Dictionary:
	if raw_text.strip_edges().is_empty():
		return {"ok": false, "reason": "empty", "payload": {}}
	var parsed: Variant = JSON.parse_string(raw_text)
	if not (parsed is Dictionary):
		return {"ok": false, "reason": "invalid_json", "payload": {}}
	var env := parsed as Dictionary
	var body := str(env.get("payload", ""))
	var expected_hash := str(env.get("sha256", ""))
	if body.is_empty() or expected_hash.is_empty():
		return {"ok": false, "reason": "missing_envelope_fields", "payload": {}}
	if compute_checksum(body) != expected_hash:
		return {"ok": false, "reason": "checksum_mismatch", "payload": {}}
	var payload_var: Variant = JSON.parse_string(body)
	if not (payload_var is Dictionary):
		return {"ok": false, "reason": "corrupt_payload", "payload": {}}
	return {"ok": true, "reason": "ok", "payload": payload_var as Dictionary}


static func save_to_path(path: String, payload: Dictionary) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(encode_envelope(payload))
	return true


static func load_from_path(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": false, "reason": "not_found", "payload": {}}
	return decode_envelope(FileAccess.get_file_as_string(path))
