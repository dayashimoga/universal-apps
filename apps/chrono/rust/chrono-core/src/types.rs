use serde::{Deserialize, Serialize};
use std::fmt;

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ChronoError(pub String);

impl fmt::Display for ChronoError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "{}", self.0)
    }
}

impl std::error::Error for ChronoError {}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize, PartialOrd, Ord)]
pub struct CivilDate {
    pub year: i32,
    pub month: u8,
    pub day: u8,
}

impl CivilDate {
    pub const fn new(year: i32, month: u8, day: u8) -> Self {
        Self { year, month, day }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize, Default)]
pub struct CalendarDelta {
    pub years: i32,
    pub months: i32,
    pub days: i32,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize, Default)]
pub struct ExactDuration {
    pub seconds: i64,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize, Default)]
#[serde(rename_all = "snake_case")]
pub enum MonthEndPolicy {
    #[default]
    Clamp,
    Overflow,
    PreserveEndOfMonth,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize, Default)]
#[serde(rename_all = "snake_case")]
pub enum Feb29Policy {
    #[default]
    ClampFeb28,
    RollMar01,
    StrictError,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize, Default)]
#[serde(rename_all = "snake_case")]
pub enum DstGapPolicy {
    #[default]
    ShiftForward,
    ShiftBackward,
    StrictError,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize, Default)]
#[serde(rename_all = "snake_case")]
pub enum DstFoldPolicy {
    #[default]
    Earlier,
    Later,
    StrictError,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum CalendarSystem {
    Gregorian,
    Iso8601,
    Julian,
    IslamicTabular,
    Hebrew,
    Lunar,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct DateDiffBreakdown {
    pub exact_days: i64,
    pub inclusive_days: i64,
    pub weeks: i64,
    pub rem_days: i64,
    pub years: i32,
    pub months: i32,
    pub days: i32,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct LunarInfo {
    pub jdn: i64,
    pub lunation_age_days: f64,
    pub illumination_pct: f64,
    pub phase_name: String,
    pub is_approximate: bool,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct HistoricalMilestone {
    pub date: String,
    pub title: String,
    pub category: String,
}
