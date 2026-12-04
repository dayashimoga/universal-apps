class_name RRConfig
extends RefCounted

const FIXED_DT: float = 1.0 / 60.0

const LANE_COUNT: int = 4
const LANE_WIDTH_M: float = 3.2
const ROAD_WIDTH_M: float = LANE_COUNT * LANE_WIDTH_M
const ROAD_HALF_M: float = ROAD_WIDTH_M * 0.5

const BASE_MIN_SPEED_MPS: float = 18.0
const BASE_CRUISE_SPEED_MPS: float = 28.0
const MAX_CRUISE_SPEED_MPS: float = 46.0
const BOOST_BONUS_MPS: float = 15.0
const BRAKE_PENALTY_MPS: float = 10.0

const LATERAL_MAX_MPS: float = 9.8
const LATERAL_ACCEL_MPS2: float = 52.0
const LATERAL_DAMPING: float = 14.0

const HITBOX_FORGIVENESS: float = 0.84
const NEAR_MISS_MARGIN_M: float = 0.90
const SAFE_CORRIDOR_WINDOW_M: float = 18.0
const SPAWN_AHEAD_M: float = 135.0
const DESPAWN_BEHIND_M: float = -22.0

const COL_ASPHALT: Color = Color("#090428")
const COL_SHOULDER: Color = Color("#1A0B40")
const COL_MAGENTA: Color = Color("#E11D8F")
const COL_HERO: Color = Color("#FF3B30")
const COL_CYAN: Color = Color("#22D3EE")
const COL_GOLD: Color = Color("#FACC15")
const COL_WHITE: Color = Color("#F8FAFC")
const COL_EMERALD: Color = Color("#10B981")
const COL_VIOLET: Color = Color("#A855F7")

const ARCHETYPES: Dictionary = {
	"hero": {
		"width_m": 1.85,
		"length_m": 4.2,
		"speed_ratio": 1.0,
		"color": "#FF3B30",
	},
	"sedan": {
		"width_m": 1.82,
		"length_m": 4.1,
		"speed_ratio": 0.48,
		"color": "#F8FAFC",
	},
	"coupe": {
		"width_m": 1.78,
		"length_m": 3.9,
		"speed_ratio": 0.58,
		"color": "#10B981",
	},
	"truck": {
		"width_m": 2.15,
		"length_m": 8.2,
		"speed_ratio": 0.36,
		"color": "#A855F7",
	},
	"bus": {
		"width_m": 2.20,
		"length_m": 9.0,
		"speed_ratio": 0.34,
		"color": "#FACC15",
	},
	"moto": {
		"width_m": 0.92,
		"length_m": 2.2,
		"speed_ratio": 0.68,
		"color": "#22D3EE",
	},
}


static func lane_center_m(lane_idx: int) -> float:
	var clamped := clampi(lane_idx, 0, LANE_COUNT - 1)
	return -ROAD_HALF_M + LANE_WIDTH_M * (float(clamped) + 0.5)


static func get_archetype(kind: String) -> Dictionary:
	if ARCHETYPES.has(kind):
		return ARCHETYPES[kind]
	return ARCHETYPES["sedan"]
