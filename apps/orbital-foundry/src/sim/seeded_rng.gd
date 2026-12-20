class_name OFSeededRng
extends RefCounted
## Deterministic 31-bit LCG for reproducible endless sector generation.

var _state: int = 1


func _init(seed_val: int = 1337) -> void:
	_state = posmod(seed_val, 2147483647)
	if _state == 0:
		_state = 1


func next_int() -> int:
	_state = posmod(_state * 48271, 2147483647)
	return _state


func next_float() -> float:
	return float(next_int()) / 2147483647.0


func range_float(lo: float, hi: float) -> float:
	return lo + (hi - lo) * next_float()


func range_int(lo: int, hi: int) -> int:
	if hi <= lo:
		return lo
	return lo + posmod(next_int(), hi - lo + 1)
