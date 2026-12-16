extends RefCounted
## Outdoor calendar. Day 1 starts in early summer, independent of system time.
const DAY_SECONDS := 1200.0
const DAYS_PER_SEASON := 7
const SEASONS := ["春", "夏", "秋", "冬"]
const PERIODS := ["清晨", "白昼", "黄昏", "星夜"]
const HOURS := [6.0, 11.0, 17.0, 20.0]

var day := 1
var hour := 8.0
var paused := false
var season: int:
	get: return (1 + floori(float(day - 1) / DAYS_PER_SEASON)) % 4
var period: int:
	get:
		if hour < HOURS[0] or hour >= HOURS[3]:
			return 3
		if hour < HOURS[1]:
			return 0
		return 1 if hour < HOURS[2] else 2

func advance(seconds: float) -> void:
	if paused or seconds <= 0.0:
		return
	var hours := hour + seconds * (24.0 / DAY_SECONDS)
	# Snap only round-off at exact minute boundaries, including midnight.
	var minute := roundf(hours * 60.0) / 60.0
	if absf(minute - hours) < 1e-9:
		hours = minute
	var crossed := floori(hours / 24.0)
	day += crossed
	hour = hours - crossed * 24.0

func next_period() -> void:
	if paused:
		return
	var target: float = HOURS[(period + 1) % HOURS.size()]
	if target <= hour:
		day += 1
	hour = target

func next_season() -> void:
	if not paused:
		day += DAYS_PER_SEASON - (day - 1) % DAYS_PER_SEASON

func caption() -> String:
	var minutes := floori(hour * 60.0)
	return "%s季  ·  %s    %02d:%02d" % [SEASONS[season], PERIODS[period], floori(minutes / 60.0), minutes % 60]
