class_name RRModes
extends RefCounted

const MODE_ENDLESS: String = "endless"
const MODE_LEVELS: String = "levels"
const MODE_MISSIONS: String = "missions"
const MODE_TIME_TRIAL: String = "time_trial"
const MODE_DAILY: String = "daily"

const LEVEL_SECTORS: Array[Dictionary] = [
	{
		"sector": 1,
		"title": "Sector 1: Neon Canyon",
		"biome": "canyon",
		"weather": "clear",
		"target_distance_m": 900.0,
		"boss_enabled": false,
		"slalom_enabled": false,
	},
	{
		"sector": 2,
		"title": "Sector 2: Rainy Palms",
		"biome": "canyon",
		"weather": "neon_rain",
		"target_distance_m": 1100.0,
		"boss_enabled": false,
		"slalom_enabled": false,
	},
	{
		"sector": 3,
		"title": "Sector 3: Cyber Downtown",
		"biome": "metropolis",
		"weather": "clear",
		"target_distance_m": 1350.0,
		"boss_enabled": false,
		"slalom_enabled": true,
	},
	{
		"sector": 4,
		"title": "Sector 4: Haze Express",
		"biome": "metropolis",
		"weather": "cyber_fog",
		"target_distance_m": 1550.0,
		"boss_enabled": false,
		"slalom_enabled": true,
	},
	{
		"sector": 5,
		"title": "Sector 5: Storm Overpass",
		"biome": "storm",
		"weather": "neon_rain",
		"target_distance_m": 1800.0,
		"boss_enabled": true,
		"slalom_enabled": false,
	},
]

const MISSION_CATALOG: Dictionary = {
	"boss_escape": {
		"title": "Mission: Boss Escape",
		"description": "Dodge the Juggernaut plasma strikes and reach 1,200 m.",
		"target_distance_m": 1200.0,
		"biome": "storm",
		"weather": "cyber_fog",
		"boss_enabled": true,
		"dual_control": false,
		"slalom_enabled": false,
	},
	"dual_control": {
		"title": "Mission 1: Dual Control",
		"description": "Pilot hero & mirrored escort drone through twin traffic lines.",
		"target_distance_m": 1100.0,
		"biome": "metropolis",
		"weather": "clear",
		"boss_enabled": false,
		"dual_control": true,
		"slalom_enabled": false,
	},
	"neon_slalom": {
		"title": "Mission: Neon Slalom",
		"description": "Thread illuminated slalom combo gates at high speed.",
		"target_distance_m": 1050.0,
		"biome": "canyon",
		"weather": "neon_rain",
		"boss_enabled": false,
		"dual_control": false,
		"slalom_enabled": true,
	},
}

const CATALOG: Dictionary = {
	"endless": {
		"title": "Endless Highway",
		"description": "Survive escalating speed tiers and chain near-misses.",
		"target_distance_m": 0.0,
		"time_limit_s": 0.0,
		"boss_enabled": false,
		"weather": "clear",
	},
	"levels": {
		"title": "Sector 1: Neon Canyon",
		"description": "Clear all 5 escalating highway sectors cleanly.",
		"target_distance_m": 900.0,
		"time_limit_s": 0.0,
		"boss_enabled": false,
		"weather": "neon_rain",
	},
	"missions": {
		"title": "Mission: Boss Escape",
		"description": "Dodge the Juggernaut plasma strikes and reach 1,200 m.",
		"target_distance_m": 1200.0,
		"time_limit_s": 0.0,
		"boss_enabled": true,
		"weather": "cyber_fog",
	},
	"time_trial": {
		"title": "45s Overdrive Sprint",
		"description": "Maximize distance in 45 seconds using boost pads & slipstream.",
		"target_distance_m": 0.0,
		"time_limit_s": 45.0,
		"boss_enabled": false,
		"weather": "clear",
	},
	"daily": {
		"title": "Daily Curated Seed",
		"description": "Identical deterministic traffic seed for every player today.",
		"target_distance_m": 1000.0,
		"time_limit_s": 0.0,
		"boss_enabled": true,
		"weather": "neon_rain",
	},
}


static func list_ids() -> Array[String]:
	return [MODE_ENDLESS, MODE_LEVELS, MODE_MISSIONS, MODE_TIME_TRIAL, MODE_DAILY]


static func list_mission_ids() -> Array[String]:
	return ["boss_escape", "dual_control", "neon_slalom"]


static func get_sector_count() -> int:
	return LEVEL_SECTORS.size()


static func get_sector_spec(sector_idx: int) -> Dictionary:
	var clamped := clampi(sector_idx, 1, LEVEL_SECTORS.size())
	return LEVEL_SECTORS[clamped - 1]


static func get_mission_spec(mission_id: String) -> Dictionary:
	if MISSION_CATALOG.has(mission_id):
		return MISSION_CATALOG[mission_id]
	return MISSION_CATALOG["boss_escape"]


static func get_spec(mode_id: String) -> Dictionary:
	if CATALOG.has(mode_id):
		return CATALOG[mode_id]
	return CATALOG[MODE_ENDLESS]


static func compute_daily_seed(date_iso: String) -> int:
	var h: int = 2166136261
	for i in range(date_iso.length()):
		h = (h ^ date_iso.unicode_at(i)) * 16777619
		h = h & 0x7FFFFFFF
	return max(1000, h)
