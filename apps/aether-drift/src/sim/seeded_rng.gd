class_name ADSeededRng
extends RefCounted
## Deterministic 32-bit xorshift PRNG for reproducible levels and replays.

var _state: int = 1


func _init(seed_value: int = 1337) -> void:
	reseed(seed_value)


func reseed(seed_value: int) -> void:
	var masked: int = seed_value & 0xFFFFFFFF
	_state = masked if masked != 0 else 0x6D2B79F5


func next_u32() -> int:
	var x: int = _state & 0xFFFFFFFF
	x = (x ^ ((x << 13) & 0xFFFFFFFF)) & 0xFFFFFFFF
	x = (x ^ (x >> 17)) & 0xFFFFFFFF
	x = (x ^ ((x << 5) & 0xFFFFFFFF)) & 0xFFFFFFFF
	_state = x if x != 0 else 1
	return _state


func next_float() -> float:
	return float(next_u32()) / 4294967296.0


func next_range(min_val: float, max_val: float) -> float:
	return min_val + (max_val - min_val) * next_float()


func next_int(min_val: int, max_val: int) -> int:
	if max_val <= min_val:
		return min_val
	var span: int = max_val - min_val + 1
	return min_val + (next_u32() % span)
