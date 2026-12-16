extends Node3D
class_name OuterKeepers

## Manages the 4 outer archipelago island keepers:
##   - lighthouse:  老守塔人 (晴汐灯塔岛)
##   - terraces:    农家阿叔 (金穗梯田岛)
##   - hotspring:   温泉老板娘 (云泉温泉岛)
##   - observatory: 观星学者 (星穹天文台)
## Registered in "outer_keepers" group so existing home-trio resident tests stay untouched.

const VisualScript := preload("res://scripts/life/art/outer_keeper_visual.gd")
const ArchipelagoDataScript := preload("res://scripts/world/archipelago_data.gd")
const Copy := preload("res://scripts/story/outer_life_copy.gd")
const MailOrdersCopy := preload("res://scripts/story/mail_orders_copy.gd")

const TALK_DISTANCE := 2.35
const GLANCE_DISTANCE := 4.40
const VISUAL_HIDE_DIST_SQ := 135.0 * 135.0
const VISUAL_SHOW_DIST_SQ := 125.0 * 125.0
const ANIM_SLEEP_DIST_SQ := 95.0 * 95.0

# Local plaza coordinates strictly inside each island's landmark clearance zone
# and 4.0m–6.8m clear of buildings, pools, and stamp signposts.
const KEEPER_SPECS := {
	"lighthouse": {
		"home": Vector2(0.8, 4.6),
		"roam": Vector2(2.6, 3.2),
		"yaw": 0.92, # Facing northeast toward the path rising from the jetty
		"order_id": "order_lighthouse",
	},
	"terraces": {
		"home": Vector2(-4.4, -4.4),
		"roam": Vector2(-2.4, -4.0),
		"yaw": 0.35, # Facing south toward the golden terraces & dock path
		"order_id": "order_terraces",
	},
	"hotspring": {
		"home": Vector2(-6.4, 4.6),
		"roam": Vector2(-5.6, 5.8),
		"yaw": -2.42, # Facing southwest toward guests arriving from the jetty
		"order_id": "order_hotspring",
	},
	"observatory": {
		"home": Vector2(-6.8, -1.6),
		"roam": Vector2(-5.8, 1.4),
		"yaw": -2.35, # Facing southwest across the marble star-plaza toward the dock
		"order_id": "order_observatory",
	},
}

class Keeper extends StaticBody3D:
	var island_id: String = ""
	var order_id: String = ""
	var spec: Dictionary = {}
	var visual: VisualScript
	var home_local: Vector2 = Vector2.ZERO
	var roam_local: Vector2 = Vector2.ZERO
	var rest_yaw: float = 0.0
	var outbound := true
	var idle_time := 4.0
	var walking := false
	var attentive := false
	var talking := false
	var placed := false
	var last_period := -1
	var casual_index := 0
	var after_index := 0
	var celebrated_all := false
	var last_line := ""

var _player: PlayerPostman
var _clock: RefCounted
var _actors: Array[Keeper] = []
var _by_id: Dictionary = {}
var speaker: Keeper
var focused := true
var _probe_shape: CapsuleShape3D

func setup(player: PlayerPostman, clock: RefCounted) -> void:
	_player = player
	_clock = clock
	for isl_spec in ArchipelagoDataScript.OUTER_ISLANDS:
		var key: String = str(isl_spec["key"])
		if not KEEPER_SPECS.has(key):
			continue
		var kspec: Dictionary = KEEPER_SPECS[key]
		var actor := Keeper.new()
		actor.name = "OuterKeeper_" + key
		actor.island_id = key
		actor.order_id = str(kspec["order_id"])
		actor.spec = isl_spec
		actor.home_local = kspec["home"]
		actor.roam_local = kspec["roam"]
		actor.rest_yaw = float(kspec["yaw"])
		actor.idle_time = 3.5 + float(_actors.size()) * 1.1
		actor.rotation.y = actor.rest_yaw
		actor.collision_layer = 1
		actor.collision_mask = 0
		add_child(actor)
		actor.add_to_group("outer_keepers")

		var shape := CapsuleShape3D.new()
		shape.radius = 0.34
		shape.height = 1.56
		var col := CollisionShape3D.new()
		col.shape = shape
		col.position.y = shape.height * 0.5
		actor.add_child(col)

		actor.visual = VisualScript.new()
		actor.add_child(actor.visual)
		actor.visual.setup(key)

		_place_local(actor, actor.home_local, true)
		var init_visible := true
		if _player and _player.global_position.distance_squared_to(actor.global_position) > VISUAL_HIDE_DIST_SQ:
			init_visible = false
		actor.visual.visible = init_visible
		actor.visual.process_mode = Node.PROCESS_MODE_INHERIT if init_visible else Node.PROCESS_MODE_DISABLED
		_actors.append(actor)
		_by_id[key] = actor

func _is_step_clear(actor: Keeper, world_p: Vector3) -> bool:
	if _player and absf(_player.global_position.y - world_p.y) < 1.5:
		var p_xz := Vector2(_player.global_position.x, _player.global_position.z)
		var next_xz := Vector2(world_p.x, world_p.z)
		var cur_xz := Vector2(actor.global_position.x, actor.global_position.z)
		if next_xz.distance_to(p_xz) < 0.74 and next_xz.distance_to(p_xz) < cur_xz.distance_to(p_xz):
			return false
	if not is_inside_tree() or not get_world_3d():
		return true
	if _probe_shape == null:
		_probe_shape = CapsuleShape3D.new()
		_probe_shape.radius = 0.30
		_probe_shape.height = 1.10
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = _probe_shape
	params.transform = Transform3D(Basis.IDENTITY, world_p + Vector3.UP * 0.94)
	params.collision_mask = 1
	var exclude: Array[RID] = [actor.get_rid()]
	if _player:
		exclude.append(_player.get_rid())
	params.exclude = exclude
	return get_world_3d().direct_space_state.intersect_shape(params, 1).is_empty()

func _place_local(actor: Keeper, local_xz: Vector2, force_snap := false) -> bool:
	var center: Vector3 = actor.spec["center"]
	var analytic_y := center.y + ArchipelagoDataScript.outer_surface_y(actor.spec, local_xz.x, local_xz.y)
	var world_p := Vector3(center.x + local_xz.x, analytic_y, center.z + local_xz.y)
	# Snap cleanly onto terrain physics collider (layer 2) whenever the island collider is present.
	if is_inside_tree() and get_world_3d():
		var query := PhysicsRayQueryParameters3D.create(world_p + Vector3.UP * 5.0, world_p - Vector3.UP * 5.0, 2)
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			if hit.normal.y < 0.78 and actor.placed and not force_snap:
				return false
			if hit.normal.y >= 0.70:
				world_p.y = hit.position.y
	if actor.placed and not force_snap and not _is_step_clear(actor, world_p):
		return false
	actor.global_position = world_p
	if not actor.placed:
		actor.placed = true
		actor.reset_physics_interpolation()
	return true

func _physics_process(delta: float) -> void:
	if not _player or not _clock:
		return
	var paused: bool = _clock.paused or not focused
	var period: int = int(_clock.period)

	for actor in _actors:
		if not actor.placed:
			_place_local(actor, actor.home_local)

		var rel := _player.global_position - actor.global_position
		var dist_sq := rel.length_squared()
		if actor.visual:
			if actor.talking:
				if not actor.visual.visible:
					actor.visual.visible = true
					actor.visual.process_mode = Node.PROCESS_MODE_INHERIT
			elif actor.visual.visible:
				if dist_sq > VISUAL_HIDE_DIST_SQ:
					actor.visual.visible = false
					actor.visual.process_mode = Node.PROCESS_MODE_DISABLED
			else:
				if dist_sq < VISUAL_SHOW_DIST_SQ:
					actor.visual.visible = true
					actor.visual.process_mode = Node.PROCESS_MODE_INHERIT

		# Sleep animation & skeletal skinning when postman is far away on another island
		if (dist_sq > ANIM_SLEEP_DIST_SQ or (actor.visual and not actor.visual.visible)) and not actor.talking:
			continue

		var dist := sqrt(dist_sq)
		var nearby := dist < GLANCE_DISTANCE and absf(rel.y) < 1.8
		actor.talking = actor == speaker
		actor.attentive = actor.talking or (nearby and not paused)
		actor.walking = false

		var facing := actor.rotation.y
		if actor.talking:
			facing = atan2(rel.x, rel.z)
		elif not paused:
			if actor.attentive:
				facing = atan2(rel.x, rel.z)
				if dist < 0.78 and not actor.talking:
					var center: Vector3 = actor.spec["center"]
					var cur_local := Vector2(actor.global_position.x - center.x, actor.global_position.z - center.z)
					var away := Vector2(-rel.x, -rel.z)
					if away.length_squared() > 0.0001:
						away = away.normalized()
						var step := delta * actor.visual.get_default_walk_speed() * 0.6
						if _place_local(actor, cur_local + away * step):
							actor.walking = true
				actor.idle_time = maxf(actor.idle_time, 1.8)
			elif period == 3:
				# Calm evening/night stance near home plaza
				var center: Vector3 = actor.spec["center"]
				var cur_local := Vector2(actor.global_position.x - center.x, actor.global_position.z - center.z)
				var to_home := actor.home_local - cur_local
				if to_home.length() > 0.12:
					facing = atan2(to_home.x, to_home.y)
					if absf(angle_difference(actor.rotation.y, facing)) < 0.7:
						var next_l := cur_local.move_toward(actor.home_local, delta * actor.visual.get_default_walk_speed() * 0.7)
						actor.walking = _place_local(actor, next_l)
				else:
					facing = actor.rest_yaw
			else:
				actor.idle_time -= delta
				var target_l := actor.roam_local if actor.outbound else actor.home_local
				var center: Vector3 = actor.spec["center"]
				var cur_local := Vector2(actor.global_position.x - center.x, actor.global_position.z - center.z)
				var to_target := target_l - cur_local
				if actor.idle_time <= 0.0:
					if to_target.length() < 0.10:
						actor.outbound = not actor.outbound
						actor.idle_time = 4.5 + fmod(float(actor.island_id.hash() & 255) * 0.03, 2.2)
					else:
						facing = atan2(to_target.x, to_target.y)
						if absf(angle_difference(actor.rotation.y, facing)) < 0.65:
							var next_l := cur_local.move_toward(target_l, delta * actor.visual.get_default_walk_speed())
							actor.walking = _place_local(actor, next_l)
				else:
					facing = actor.rest_yaw if not actor.outbound else atan2(actor.roam_local.x - actor.home_local.x, actor.roam_local.y - actor.home_local.y)

		if not paused or actor.talking:
			actor.rotation.y = rotate_toward(actor.rotation.y, facing, delta * 3.8)
		if not paused or actor.talking:
			actor.visual.tick(delta, actor.walking, actor.talking, actor.attentive, period)

func nearest() -> Keeper:
	var best: Keeper = null
	var limit := GLANCE_DISTANCE
	for actor in _actors:
		if not actor.placed:
			continue
		var diff := _player.global_position - actor.global_position
		var d := diff.length()
		if d < limit and absf(diff.y) < 1.8:
			best = actor
			limit = d
	return best

func in_reach(actor: Keeper) -> bool:
	if not actor or not actor.placed or not _player or not _player.is_on_floor():
		return false
	var diff := _player.global_position - actor.global_position
	return diff.length() <= TALK_DISTANCE and absf(diff.y) < 1.6

func get_keeper(island_id: String) -> Keeper:
	return _by_id.get(island_id, null)

func get_pending_order(actor: Keeper, mail) -> Dictionary:
	if not actor or mail == null:
		return {}
	return mail.get_active_order_for_island(actor.island_id)

func prompt(actor: Keeper, mail = null) -> String:
	if not actor or not Copy.KEEPERS.has(actor.island_id):
		return ""
	var pending := get_pending_order(actor, mail)
	if not pending.is_empty():
		var name_str := str(Copy.KEEPERS[actor.island_id].get("name", ""))
		return str(MailOrdersCopy.UI.get("deliver_prompt_fmt", "递交信件 · %s")) % name_str
	return str(Copy.KEEPERS[actor.island_id].get("prompt", ""))

func begin(actor: Keeper, mail = null) -> Dictionary:
	speaker = actor
	actor.talking = true
	var info: Dictionary = Copy.KEEPERS[actor.island_id]
	var period := int(_clock.period) if _clock else 1
	var delivered: bool = mail != null and (actor.order_id in mail.delivered_orders)
	var all_stamps: bool = mail != null and mail.collected_stamps.size() >= mail.STAMP_ORDER.size()

	var line := ""
	if all_stamps and not actor.celebrated_all and not str(info.get("after_all_stamps", "")).is_empty():
		actor.celebrated_all = true
		line = str(info["after_all_stamps"])
	elif delivered and actor.after_index < (info["after_delivery"] as Array).size():
		line = str(info["after_delivery"][actor.after_index])
		actor.after_index += 1
	elif actor.last_period != period:
		var periods: Array = info["periods"]
		line = str(periods[clampi(period, 0, periods.size() - 1)])
		actor.last_period = period
	else:
		var casual: Array = info["casual"]
		line = str(casual[actor.casual_index % casual.size()])
		actor.casual_index += 1

	actor.last_line = line
	return {
		"name": str(info["name"]),
		"line": line,
		"close": Copy.CLOSE,
	}

func finish() -> void:
	if speaker:
		speaker.talking = false
	speaker = null
