class_name RRModes
extends RefCounted

const MODE_ENDLESS: String = "endless"
const MODE_LEVELS: String = "levels"
const MODE_MISSIONS: String = "missions"
const MODE_TIME_TRIAL: String = "time_trial"
const MODE_DAILY: String = "daily"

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
		"title": "Sector 1: Neon Corridor",
		"description": "Reach 900 m intact through dense rush-hour traffic.",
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
