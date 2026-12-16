extends RefCounted
class_name MailManager

## Core postal delivery loop, commemorative stamp album ledger, reply archive,
## and local JSON auto-save manager for Cloud Mail (《云上来信》).

const Copy := preload("res://scripts/story/mail_orders_copy.gd")

const DEFAULT_SAVE_PATH := "user://cloud_mail_save.json"
const SAVE_VERSION := 1
const STAMP_ORDER: Array[String] = [
	"meadow", "windmill", "forest", "lighthouse", "terraces", "hotspring", "observatory"
]

signal state_changed
signal stamp_earned(stamp_id: String, stamp_info: Dictionary, all_complete: bool)
signal wave_picked_up(wave: int, orders: Array[Dictionary])
signal progress_saved

var save_path := DEFAULT_SAVE_PATH
var persistence_enabled := true

var accepted_waves: Array[int] = []
var delivered_orders: Array[String] = []
var collected_stamps: Array[String] = []
var stamp_records: Dictionary = {} # stamp_id -> {day, season, place}
var reply_archive: Array[Dictionary] = [] # [{id, title, body, signature, place, season, stamp_id, day}]
var tracked_order_id := ""

# Restorable world metadata from save file
var loaded_from_save := false
var saved_day := 1
var saved_hour := 8.0
var saved_season_index := 0
var saved_dock_id := "meadow"

static func is_headless_runtime() -> bool:
	return DisplayServer.get_name() == "headless"

static func load_summary(path: String = DEFAULT_SAVE_PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"has_save": false, "stamps_count": 0, "total_stamps": STAMP_ORDER.size(), "delivered_count": 0, "day": 1}
	var f := FileAccess.open(path, FileAccess.READ)
	if not f:
		return {"has_save": false, "stamps_count": 0, "total_stamps": STAMP_ORDER.size(), "delivered_count": 0, "day": 1}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not parsed is Dictionary:
		return {"has_save": false, "stamps_count": 0, "total_stamps": STAMP_ORDER.size(), "delivered_count": 0, "day": 1}
	var data: Dictionary = parsed
	var stamps: Array = data.get("collected_stamps", [])
	var delivered: Array = data.get("delivered_orders", [])
	return {
		"has_save": true,
		"stamps_count": stamps.size(),
		"total_stamps": STAMP_ORDER.size(),
		"delivered_count": delivered.size(),
		"day": int(data.get("day", 1)),
	}

static func clear_save(path: String = DEFAULT_SAVE_PATH) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func setup(path: String = DEFAULT_SAVE_PATH, enable_persistence: bool = not is_headless_runtime()) -> void:
	save_path = path
	persistence_enabled = enable_persistence
	accepted_waves.clear()
	delivered_orders.clear()
	collected_stamps.clear()
	stamp_records.clear()
	reply_archive.clear()
	tracked_order_id = ""
	loaded_from_save = false
	if persistence_enabled and FileAccess.file_exists(save_path):
		_load_from_disk()
	_refresh_tracked_order()

func get_all_orders() -> Array[Dictionary]:
	return Copy.ORDERS

func get_order_by_id(order_id: String) -> Dictionary:
	for o in Copy.ORDERS:
		if str(o.get("id", "")) == order_id:
			return o
	return {}

func get_stamp_info(stamp_id: String) -> Dictionary:
	if Copy.STAMPS.has(stamp_id):
		return Copy.STAMPS[stamp_id]
	return {}

func is_all_stamps_collected() -> bool:
	return collected_stamps.size() >= STAMP_ORDER.size()

func is_wave_unlocked(wave: int) -> bool:
	if wave <= 1:
		return true
	# Wave N unlocks once all orders in Wave N-1 are delivered (or all prior waves' stamps collected)
	for o in Copy.ORDERS:
		if int(o.get("wave", 1)) == wave - 1:
			if str(o.get("id", "")) not in delivered_orders:
				return false
	return true

func next_available_wave() -> int:
	for wave in [1, 2, 3]:
		if wave not in accepted_waves and is_wave_unlocked(wave):
			return wave
	return 0

func has_pickup_available() -> bool:
	return next_available_wave() > 0

func pickup_next_wave(clock = null, dock_id: String = "") -> Array[Dictionary]:
	var wave := next_available_wave()
	if wave <= 0:
		return []
	accepted_waves.append(wave)
	var picked: Array[Dictionary] = []
	for o in Copy.ORDERS:
		if int(o.get("wave", 1)) == wave and str(o.get("id", "")) not in delivered_orders:
			picked.append(o)
	_refresh_tracked_order()
	save_now(clock, dock_id)
	wave_picked_up.emit(wave, picked)
	state_changed.emit()
	return picked

func get_active_orders() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for o in Copy.ORDERS:
		var oid := str(o.get("id", ""))
		if int(o.get("wave", 1)) in accepted_waves and oid not in delivered_orders:
			out.append(o)
	return out

func get_active_order_for_spot(spot_id: String) -> Dictionary:
	for o in get_active_orders():
		if str(o.get("target_spot", "")) == spot_id:
			return o
	return {}

func get_active_order_for_island(island_id: String) -> Dictionary:
	for o in get_active_orders():
		if str(o.get("target_island", "")) == island_id:
			return o
	return {}

func get_pending_island_ids() -> Array[String]:
	var out: Array[String] = []
	for o in get_active_orders():
		var isl := str(o.get("target_island", ""))
		if not isl.is_empty() and isl not in out:
			out.append(isl)
	return out

func get_tracked_island_id() -> String:
	if not tracked_order_id.is_empty():
		var o := get_order_by_id(tracked_order_id)
		if not o.is_empty() and str(o.get("id", "")) not in delivered_orders:
			return str(o.get("target_island", ""))
	var active := get_active_orders()
	if not active.is_empty():
		return str(active[0].get("target_island", ""))
	return ""

func set_tracked_order(order_id: String, clock = null, dock_id: String = "") -> void:
	if order_id in delivered_orders:
		return
	var o := get_order_by_id(order_id)
	if o.is_empty():
		return
	if int(o.get("wave", 1)) not in accepted_waves:
		return
	tracked_order_id = order_id
	save_now(clock, dock_id)
	state_changed.emit()

func deliver_order(order_id: String, clock = null, dock_id: String = "") -> Dictionary:
	var order := get_order_by_id(order_id)
	if order.is_empty() or order_id in delivered_orders:
		return {}
	if int(order.get("wave", 1)) not in accepted_waves:
		accepted_waves.append(int(order.get("wave", 1)))
	delivered_orders.append(order_id)

	var stamp_id := str(order.get("stamp_id", ""))
	var is_new_stamp := _record_stamp_internal(stamp_id, clock)
	var day_num := int(clock.day) if clock != null else saved_day
	var season_lbl := _season_label(clock)
	var stamp_info := get_stamp_info(stamp_id)
	var place_name := str(stamp_info.get("place", ""))

	var reply_entry := {
		"id": order_id,
		"title": str(order.get("reply_title", "")),
		"body": str(order.get("reply_body", "")),
		"signature": str(order.get("reply_signature", "")),
		"place": place_name,
		"season": season_lbl,
		"stamp_id": stamp_id,
		"day": day_num,
	}
	reply_archive.push_front(reply_entry)

	var next_wave := next_available_wave()
	_refresh_tracked_order()
	save_now(clock, dock_id)
	if is_new_stamp:
		stamp_earned.emit(stamp_id, stamp_info, collected_stamps.size() >= STAMP_ORDER.size())
	state_changed.emit()
	return {
		"order": order,
		"reply": reply_entry,
		"stamp_id": stamp_id,
		"stamp_info": stamp_info,
		"is_new_stamp": is_new_stamp,
		"next_wave_unlocked": next_wave,
		"all_stamps_complete": collected_stamps.size() >= STAMP_ORDER.size(),
	}

func record_free_stamp(stamp_id: String, clock = null, dock_id: String = "") -> bool:
	var is_new := _record_stamp_internal(stamp_id, clock)
	if is_new:
		save_now(clock, dock_id)
		var info := get_stamp_info(stamp_id)
		stamp_earned.emit(stamp_id, info, collected_stamps.size() >= STAMP_ORDER.size())
		state_changed.emit()
	return is_new

func _record_stamp_internal(stamp_id: String, clock) -> bool:
	if stamp_id.is_empty() or not Copy.STAMPS.has(stamp_id):
		return false
	if stamp_id in collected_stamps:
		return false
	collected_stamps.append(stamp_id)
	var day_num := int(clock.day) if clock != null else saved_day
	var season_lbl := _season_label(clock)
	var info := get_stamp_info(stamp_id)
	stamp_records[stamp_id] = {
		"day": day_num,
		"season": season_lbl,
		"place": str(info.get("place", "")),
	}
	return true

func _season_label(clock) -> String:
	if clock == null:
		return "夏季"
	var idx := int(clock.season)
	if idx >= 0 and idx < clock.SEASONS.size():
		return str(clock.SEASONS[idx]) + "季"
	return "夏季"

func _refresh_tracked_order() -> void:
	if not tracked_order_id.is_empty() and tracked_order_id not in delivered_orders:
		var o := get_order_by_id(tracked_order_id)
		if not o.is_empty() and int(o.get("wave", 1)) in accepted_waves:
			return
	var active := get_active_orders()
	tracked_order_id = str(active[0].get("id", "")) if not active.is_empty() else ""

func save_now(clock = null, dock_id: String = "") -> bool:
	if clock != null:
		saved_day = int(clock.day)
		saved_hour = float(clock.hour)
		saved_season_index = int(clock.season)
	if not dock_id.is_empty():
		saved_dock_id = dock_id
	if not persistence_enabled:
		return false
	var payload := {
		"version": SAVE_VERSION,
		"accepted_waves": accepted_waves,
		"delivered_orders": delivered_orders,
		"collected_stamps": collected_stamps,
		"stamp_records": stamp_records,
		"reply_archive": reply_archive,
		"tracked_order_id": tracked_order_id,
		"day": saved_day,
		"hour": saved_hour,
		"season": saved_season_index,
		"dock_id": saved_dock_id,
	}
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if not f:
		return false
	f.store_string(JSON.stringify(payload, "\t"))
	f.close()
	progress_saved.emit()
	return true

func _load_from_disk() -> void:
	var f := FileAccess.open(save_path, FileAccess.READ)
	if not f:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not parsed is Dictionary:
		return
	var data: Dictionary = parsed
	for w in data.get("accepted_waves", []):
		var wi := int(w)
		if wi not in accepted_waves:
			accepted_waves.append(wi)
	for oid in data.get("delivered_orders", []):
		var s := str(oid)
		if not s.is_empty() and s not in delivered_orders:
			delivered_orders.append(s)
	for sid in data.get("collected_stamps", []):
		var s := str(sid)
		if Copy.STAMPS.has(s) and s not in collected_stamps:
			collected_stamps.append(s)
	var recs: Variant = data.get("stamp_records", {})
	if recs is Dictionary:
		stamp_records = recs.duplicate(true)
	var reps: Variant = data.get("reply_archive", [])
	if reps is Array:
		for r in reps:
			if r is Dictionary:
				reply_archive.append(r.duplicate(true))
	tracked_order_id = str(data.get("tracked_order_id", ""))
	saved_day = maxi(1, int(data.get("day", 1)))
	saved_hour = clampf(float(data.get("hour", 8.0)), 0.0, 23.99)
	saved_season_index = clampi(int(data.get("season", 0)), 0, 3)
	saved_dock_id = str(data.get("dock_id", "meadow"))
	loaded_from_save = true
