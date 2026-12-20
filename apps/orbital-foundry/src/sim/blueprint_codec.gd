class_name OFBlueprintCodec
extends RefCounted
## Compact versioned Base64 blueprint encoder/decoder with strict schema validation.

const PREFIX := "OF1:"
const ALLOWED_TYPES := ["rail", "deflector", "splitter", "well"]


static func encode(puzzle_id: String, parts: Array) -> String:
	var payload := {
		"v": 1,
		"p": puzzle_id,
		"parts": parts,
	}
	var raw_json: String = JSON.stringify(payload)
	var encoded: String = Marshalls.utf8_to_base64(raw_json)
	return PREFIX + encoded


static func decode(code: String) -> Dictionary:
	var trimmed: String = code.strip_edges()
	if not trimmed.begins_with(PREFIX):
		return _fail("invalid_prefix")
	var b64: String = trimmed.substr(PREFIX.length())
	var raw_json: String = Marshalls.base64_to_utf8(b64) if not b64.is_empty() else ""
	var parsed: Variant = JSON.parse_string(raw_json) if not raw_json.is_empty() else null
	if not (parsed is Dictionary):
		return _fail("invalid_payload")
	var dict: Dictionary = parsed
	if int(dict.get("v", 0)) != 1 or not (dict.get("parts") is Array):
		return _fail("invalid_schema")
	var validated: Array[Dictionary] = _validate_parts(dict["parts"])
	if validated.size() != (dict["parts"] as Array).size():
		return _fail("invalid_part")
	return {
		"ok": true,
		"error": "",
		"puzzle_id": str(dict.get("p", "")),
		"parts": validated,
	}


static func _validate_parts(raw_parts: Array) -> Array[Dictionary]:
	var validated: Array[Dictionary] = []
	for raw in raw_parts:
		if not (raw is Dictionary):
			break
		var ptype: String = str(raw.get("type", ""))
		if not (ptype in ALLOWED_TYPES):
			break
		validated.append((raw as Dictionary).duplicate(true))
	return validated


static func _fail(reason: String) -> Dictionary:
	return {"ok": false, "error": reason, "puzzle_id": "", "parts": []}
