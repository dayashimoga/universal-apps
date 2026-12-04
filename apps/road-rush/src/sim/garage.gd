class_name RRGarage
extends RefCounted

const VEHICLES: Dictionary = {
	"crimson_viper": {
		"name": "Crimson Viper",
		"color": "#FF3B30",
		"cost": 0,
		"accel": 1.0,
		"handling": 1.0,
		"boost_cap": 1.0,
		"base_shields": 0,
	},
	"cyan_phantom": {
		"name": "Cyan Phantom",
		"color": "#22D3EE",
		"cost": 450,
		"accel": 1.08,
		"handling": 1.18,
		"boost_cap": 1.20,
		"base_shields": 0,
	},
	"emerald_apex": {
		"name": "Emerald Apex",
		"color": "#10B981",
		"cost": 900,
		"accel": 1.16,
		"handling": 1.15,
		"boost_cap": 1.15,
		"base_shields": 1,
	},
	"gold_valkyrie": {
		"name": "Gold Valkyrie",
		"color": "#FACC15",
		"cost": 1600,
		"accel": 1.24,
		"handling": 1.26,
		"boost_cap": 1.35,
		"base_shields": 2,
	},
}

const UPGRADE_COSTS: Array[int] = [150, 320, 600, 1000]
const MAX_UPGRADE_LEVEL: int = 4

var credits: int = 0
var unlocked_vehicles: Array[String] = ["crimson_viper"]
var selected_vehicle: String = "crimson_viper"
var upgrades: Dictionary = {
	"accel": 0,
	"handling": 0,
	"boost": 0,
	"shield": 0,
	"magnet": 0,
}


static func vehicle_ids() -> Array[String]:
	return ["crimson_viper", "cyan_phantom", "emerald_apex", "gold_valkyrie"]


func is_unlocked(vehicle_id: String) -> bool:
	return unlocked_vehicles.has(vehicle_id)


func unlock_or_select(vehicle_id: String) -> bool:
	if not VEHICLES.has(vehicle_id):
		return false
	if is_unlocked(vehicle_id):
		selected_vehicle = vehicle_id
		return true
	var cost := int(VEHICLES[vehicle_id]["cost"])
	if credits < cost:
		return false
	credits -= cost
	unlocked_vehicles.append(vehicle_id)
	selected_vehicle = vehicle_id
	return true


func upgrade_cost(stat_key: String) -> int:
	var lvl := int(upgrades.get(stat_key, 0))
	if lvl >= MAX_UPGRADE_LEVEL:
		return -1
	return UPGRADE_COSTS[lvl]


func buy_upgrade(stat_key: String) -> bool:
	if not upgrades.has(stat_key):
		return false
	var cost := upgrade_cost(stat_key)
	if cost < 0 or credits < cost:
		return false
	credits -= cost
	upgrades[stat_key] = int(upgrades[stat_key]) + 1
	return true


func compute_effective_stats() -> Dictionary:
	var base: Dictionary = VEHICLES.get(selected_vehicle, VEHICLES["crimson_viper"])
	return {
		"vehicle_id": selected_vehicle,
		"color": str(base["color"]),
		"accel": float(base["accel"]) + float(upgrades.get("accel", 0)) * 0.08,
		"handling": float(base["handling"]) + float(upgrades.get("handling", 0)) * 0.09,
		"boost_drain_scale": maxf(0.45, 1.0 - float(upgrades.get("boost", 0)) * 0.10),
		"boost_mult": float(base["boost_cap"]) + float(upgrades.get("boost", 0)) * 0.10,
		"shields": int(base["base_shields"]) + mini(2, int(upgrades.get("shield", 0))),
		"magnet_radius_m": 1.6 + float(upgrades.get("magnet", 0)) * 1.15,
	}


func to_dict() -> Dictionary:
	return {
		"credits": credits,
		"unlocked_vehicles": unlocked_vehicles.duplicate(),
		"selected_vehicle": selected_vehicle,
		"upgrades": upgrades.duplicate(),
	}


func load_from_dict(data: Dictionary) -> void:
	credits = max(0, int(data.get("credits", 0)))
	var unlocked_raw: Variant = data.get("unlocked_vehicles", ["crimson_viper"])
	unlocked_vehicles = ["crimson_viper"]
	if unlocked_raw is Array:
		for v in unlocked_raw:
			var id := str(v)
			if VEHICLES.has(id) and not unlocked_vehicles.has(id):
				unlocked_vehicles.append(id)
	var sel := str(data.get("selected_vehicle", "crimson_viper"))
	selected_vehicle = sel if is_unlocked(sel) else "crimson_viper"
	var up_raw: Variant = data.get("upgrades", {})
	if up_raw is Dictionary:
		for key in upgrades.keys():
			upgrades[key] = clampi(int(up_raw.get(key, 0)), 0, MAX_UPGRADE_LEVEL)
