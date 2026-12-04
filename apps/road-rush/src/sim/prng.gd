class_name RRSeededRng
extends RefCounted

var seed_value: int = 1337
var _rng := RandomNumberGenerator.new()


func _init(initial_seed: int = 1337) -> void:
	reseed(initial_seed)


func reseed(new_seed: int) -> void:
	seed_value = new_seed
	_rng.seed = new_seed


func next_float() -> float:
	return _rng.randf()


func next_range_f(low: float, high: float) -> float:
	return _rng.randf_range(low, high)


func next_int_range(low: int, high: int) -> int:
	return _rng.randi_range(low, high)


func pick_index(count: int) -> int:
	if count <= 1:
		return 0
	return _rng.randi_range(0, count - 1)
