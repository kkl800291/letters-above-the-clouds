extends Node3D
class_name WeatherSystem

## Early-summer Miyazaki drizzle weather system (初夏细雨).
## Features:
##   - 680 fine camera-aligned rain streaks in 1 GPU MultiMesh draw call with world-spanning AABB
##     (never frustum-culled on distant outer islands) and soft near-lens fade.
##   - 64 delicate physical raycast-grounded raindrop splashes oriented strictly flush to the real
##     3D surface normal (terrain, bridges, docks, stone steps, roofs — never floating or clipping
##     sideways on slopes!) plus crisp tiny upward splash droplets on impact.
##   - Smooth fade-in/out driving Daylight atmospheric softness & Soundscape rain patter audio bed.
##   - Default starts clear (intensity = 0.0, 0 draw calls); press U to toggle (auto-clears in Winter).

signal weather_changed(raining: bool)

const RAIN_SHADER := preload("res://shaders/weather_rain.gdshader")
const ARCHIPELAGO_DATA := preload("res://scripts/world/archipelago_data.gd")
const STREAK_COUNT := 680
const RIPPLE_COUNT := 64
const MAX_RAYCASTS_PER_FRAME := 10
const BOX_SIZE := Vector3(28.0, 22.0, 28.0)
const FADE_DURATION := 2.6
const HOTSPRING_CENTER := Vector3(168.0, 8.0, 132.0)
const HOTSPRING_POOLS := [
	Vector3(-4.0, -5.0, 4.45),
	Vector3(5.5, 1.5, 5.30),
	Vector3(10.0, 10.0, 4.25),
]

var target_drizzle: bool = false
var intensity: float = 0.0
var auto_cycle_enabled: bool = true

var _island: Node3D
var _streaks_mmi: MultiMeshInstance3D
var _streaks_mat: ShaderMaterial
var _ripples_mmi: MultiMeshInstance3D
var _ripples_mm: MultiMesh
var _ripples_mat: StandardMaterial3D
var _splashes_mmi: MultiMeshInstance3D
var _splashes_mm: MultiMesh
var _splashes_mat: StandardMaterial3D
var _ripples: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _cycle_timer: float = 320.0
var _last_season: int = 1
var _ray_query: PhysicsRayQueryParameters3D
var _hotspring_pool_ys: PackedFloat32Array = PackedFloat32Array()
var _ripple_cursor: int = 0
var _streaks_active: bool = false

func setup(island: Node3D) -> void:
	name = "WeatherSystem"
	_island = island
	_rng.seed = 20260606
	_ray_query = PhysicsRayQueryParameters3D.new()
	_ray_query.collision_mask = 3
	_init_hotspring_pool_ys()
	_build_rain_streaks()
	_build_splash_ripples()
	_apply_visuals(Vector3.ZERO, 8.0, false)

func _init_hotspring_pool_ys() -> void:
	_hotspring_pool_ys.resize(HOTSPRING_POOLS.size())
	var hs_spec: Dictionary = {}
	for spec in ARCHIPELAGO_DATA.OUTER_ISLANDS:
		if spec["key"] == "hotspring":
			hs_spec = spec
			break
	for i in range(HOTSPRING_POOLS.size()):
		var pool: Vector3 = HOTSPRING_POOLS[i]
		if not hs_spec.is_empty():
			_hotspring_pool_ys[i] = HOTSPRING_CENTER.y + ARCHIPELAGO_DATA.outer_surface_y(hs_spec, pool.x, pool.y) + 0.56
		else:
			_hotspring_pool_ys[i] = HOTSPRING_CENTER.y + 0.56

func is_raining() -> bool:
	return target_drizzle or intensity > 0.05

func set_drizzle(active: bool, immediate: bool = false) -> void:
	var changed := target_drizzle != active
	target_drizzle = active
	if immediate:
		intensity = 1.0 if active else 0.0
		var raw_center: Variant = _streaks_mat.get_shader_parameter("box_center") if _streaks_mat else null
		var safe_center: Vector3 = raw_center if raw_center is Vector3 else Vector3.ZERO
		_apply_visuals(safe_center, 8.0, false)
	if changed:
		_cycle_timer = _rng.randf_range(240.0, 390.0) if not active else _rng.randf_range(160.0, 240.0)
		weather_changed.emit(active)

func toggle_drizzle() -> bool:
	set_drizzle(not target_drizzle, false)
	return target_drizzle

func update_weather(
	delta: float,
	focus_pos: Vector3,
	hour: float,
	season: int,
	flying: bool,
	paused: bool
) -> void:
	var dt := clampf(delta, 0.0, 0.1)
	_last_season = season

	if season == 3 and target_drizzle:
		set_drizzle(false, false)

	if not paused and auto_cycle_enabled and season in [0, 1]:
		_cycle_timer -= dt
		if _cycle_timer <= 0.0:
			set_drizzle(not target_drizzle, false)

	var target := 1.0 if target_drizzle else 0.0
	if absf(intensity - target) > 0.0005:
		intensity = move_toward(intensity, target, dt / FADE_DURATION)
	else:
		intensity = target

	_apply_visuals(focus_pos, hour, flying)
	if intensity > 0.015 and not flying and not paused:
		_tick_ripples(dt, focus_pos)
	else:
		if _ripples_mmi:
			_ripples_mmi.visible = false
		if _splashes_mmi:
			_splashes_mmi.visible = false

func get_streak_count() -> int:
	return STREAK_COUNT if (_streaks_mmi and _streaks_mmi.visible) else 0

func get_active_ripple_count() -> int:
	if not _ripples_mmi or not _ripples_mmi.visible:
		return 0
	var n := 0
	for r in _ripples:
		if bool(r["alive"]):
			n += 1
	return n

func _build_rain_streaks() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)

	_streaks_mat = ShaderMaterial.new()
	_streaks_mat.shader = RAIN_SHADER
	_streaks_mat.set_shader_parameter("opacity", 0.0)
	_streaks_mat.set_shader_parameter("box_size", BOX_SIZE)

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = STREAK_COUNT

	for i in range(STREAK_COUNT):
		var p := Vector3(
			_rng.randf_range(-BOX_SIZE.x * 0.5, BOX_SIZE.x * 0.5),
			_rng.randf_range(-BOX_SIZE.y * 0.5, BOX_SIZE.y * 0.5),
			_rng.randf_range(-BOX_SIZE.z * 0.5, BOX_SIZE.z * 0.5)
		)
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, p))
		mm.set_instance_custom_data(i, Color(
			_rng.randf(),
			_rng.randf_range(0.86, 1.22),
			_rng.randf_range(0.72, 1.15),
			_rng.randf_range(0.009, 0.015)
		))

	_streaks_mmi = MultiMeshInstance3D.new()
	_streaks_mmi.name = "SummerDrizzleStreaks"
	_streaks_mmi.multimesh = mm
	_streaks_mmi.material_override = _streaks_mat
	_streaks_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_streaks_mmi.custom_aabb = AABB(Vector3(-420.0, -60.0, -420.0), Vector3(840.0, 240.0, 840.0))
	_streaks_mmi.visible = false
	add_child(_streaks_mmi)

func _build_splash_ripples() -> void:
	# Delicate single crisp water-splash ring texture (subtle & realistic, never thick white bullseyes)
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in range(32):
		for x in range(32):
			var u := (float(x) + 0.5) / 16.0 - 1.0
			var v := (float(y) + 0.5) / 16.0 - 1.0
			var d := sqrt(u * u + v * v)
			var ring := exp(-pow((d - 0.78) / 0.11, 2.0))
			var a := clampf(ring * (1.0 - smoothstep(0.90, 1.0, d)), 0.0, 1.0)
			img.set_pixel(x, y, Color(0.94, 0.98, 1.0, a * 0.72))
	var tex := ImageTexture.create_from_image(img)

	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)

	_ripples_mat = StandardMaterial3D.new()
	_ripples_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ripples_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ripples_mat.albedo_texture = tex
	_ripples_mat.vertex_color_use_as_albedo = true
	_ripples_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ripples_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED

	_ripples_mm = MultiMesh.new()
	_ripples_mm.transform_format = MultiMesh.TRANSFORM_3D
	_ripples_mm.use_colors = true
	_ripples_mm.mesh = quad
	_ripples_mm.instance_count = RIPPLE_COUNT

	# Tiny hollow crisp vertical water-droplet rebound crown at exact landing point
	var crown := CylinderMesh.new()
	crown.top_radius = 0.018
	crown.bottom_radius = 0.006
	crown.height = 0.042
	crown.radial_segments = 6
	crown.cap_top = false
	crown.cap_bottom = false

	_splashes_mat = StandardMaterial3D.new()
	_splashes_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_splashes_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_splashes_mat.vertex_color_use_as_albedo = true
	_splashes_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_splashes_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED

	_splashes_mm = MultiMesh.new()
	_splashes_mm.transform_format = MultiMesh.TRANSFORM_3D
	_splashes_mm.use_colors = true
	_splashes_mm.mesh = crown
	_splashes_mm.instance_count = RIPPLE_COUNT

	var hidden_xf := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.001), Vector3(0.0, -500.0, 0.0))
	_ripples.clear()
	for i in range(RIPPLE_COUNT):
		_ripples_mm.set_instance_transform(i, hidden_xf)
		_ripples_mm.set_instance_color(i, Color(1, 1, 1, 0))
		_splashes_mm.set_instance_transform(i, hidden_xf)
		_splashes_mm.set_instance_color(i, Color(1, 1, 1, 0))
		_ripples.append({
			"alive": false,
			"hidden": true,
			"crown_hidden": true,
			"pos": Vector3(0.0, -500.0, 0.0),
			"basis": Basis.IDENTITY,
			"normal": Vector3.UP,
			"age": _rng.randf_range(0.0, 0.40),
			"life": _rng.randf_range(0.28, 0.44),
			"max_r": _rng.randf_range(0.11, 0.21),
		})

	_ripples_mmi = MultiMeshInstance3D.new()
	_ripples_mmi.name = "DrizzleSplashRipples"
	_ripples_mmi.multimesh = _ripples_mm
	_ripples_mmi.material_override = _ripples_mat
	_ripples_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ripples_mmi.custom_aabb = AABB(Vector3(-420.0, -60.0, -420.0), Vector3(840.0, 240.0, 840.0))
	_ripples_mmi.visible = false
	add_child(_ripples_mmi)

	_splashes_mmi = MultiMeshInstance3D.new()
	_splashes_mmi.name = "DrizzleImpactCrowns"
	_splashes_mmi.multimesh = _splashes_mm
	_splashes_mmi.material_override = _splashes_mat
	_splashes_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_splashes_mmi.custom_aabb = AABB(Vector3(-420.0, -60.0, -420.0), Vector3(840.0, 240.0, 840.0))
	_splashes_mmi.visible = false
	add_child(_splashes_mmi)

func _apply_visuals(focus_pos: Vector3, hour: float, flying: bool) -> void:
	if not _streaks_mmi or not _streaks_mat:
		return
	var active := intensity > 0.004
	if not active:
		if _streaks_active or _streaks_mmi.visible:
			_streaks_active = false
			_streaks_mmi.visible = false
			_streaks_mat.set_shader_parameter("opacity", 0.0)
		return
	_streaks_active = true
	_streaks_mmi.visible = true

	var dawn := smoothstep(4.3, 6.25, hour) * (1.0 - smoothstep(6.25, 9.75, hour))
	var dusk := smoothstep(15.5, 18.0, hour) * (1.0 - smoothstep(18.0, 20.5, hour))
	var night := 1.0 - smoothstep(4.5, 6.7, hour) + smoothstep(18.1, 20.5, hour)
	var warmth := clampf(dawn * 0.5 + dusk, 0.0, 1.0)
	var tint := Color(0.88, 0.95, 1.0).lerp(Color(0.99, 0.87, 0.78), warmth * 0.65).lerp(Color(0.68, 0.80, 0.98), night * 0.75)

	var center := Vector3(focus_pos.x, focus_pos.y + (2.5 if flying else 3.2), focus_pos.z)
	_streaks_mat.set_shader_parameter("box_center", center)
	_streaks_mat.set_shader_parameter("opacity", intensity * (0.82 if flying else 1.0))
	_streaks_mat.set_shader_parameter("rain_tint", tint)
	_streaks_mat.set_shader_parameter("wind_x", 2.2 if flying else 1.25)

static func _basis_from_normal(n: Vector3) -> Basis:
	# Build orthonormal basis where local +Z points along surface normal n (for QuadMesh facing +Z)
	var z_axis := n.normalized()
	var ref := Vector3.RIGHT if absf(z_axis.x) < 0.9 else Vector3.FORWARD
	var x_axis := ref.cross(z_axis).normalized()
	var y_axis := z_axis.cross(x_axis).normalized()
	return Basis(x_axis, y_axis, z_axis)

static func _up_basis_from_normal(n: Vector3) -> Basis:
	var y_axis := n.normalized()
	var ref := Vector3.RIGHT if absf(y_axis.x) < 0.9 else Vector3.FORWARD
	var x_axis := ref.cross(y_axis).normalized()
	var z_axis := x_axis.cross(y_axis).normalized()
	return Basis(x_axis, y_axis, z_axis)

func _raycast_landing(space: PhysicsDirectSpaceState3D, wx: float, wz: float, focus_y: float) -> Dictionary:
	if not space:
		return {}
	# Cast from high above roofs/trees straight down across Layers 1+2.
	# If the ray hits a Layer-1-only collider first (invisible building box, tree trunk, bridge rail,
	# fence, player/NPC capsule), we SKIP spawning so ripples never float on invisible box tops or
	# appear underneath dry roofs/canopies! Only exposed Layer-2 surfaces (terrain/bridges/docks/stairs) land.
	if not _ray_query:
		_ray_query = PhysicsRayQueryParameters3D.new()
		_ray_query.collision_mask = 3
	_ray_query.from = Vector3(wx, focus_y + 12.0, wz)
	_ray_query.to = Vector3(wx, focus_y - 8.5, wz)
	var hit := space.intersect_ray(_ray_query)
	if hit.is_empty():
		return {}
	var col := hit.get("collider") as CollisionObject3D
	if col == null or (col.collision_layer & 2) == 0:
		return {}
	var n: Vector3 = hit["normal"]
	# Only land on walkable upward-facing surfaces (paths, gentle meadows, bridges, stairs, docks), never steep banks
	if n.y < 0.76:
		return {}
	var pos: Vector3 = hit["position"]
	var is_water := false

	# Lift riverbed hits on Windbell Meadow directly onto the real turquoise stream surface
	if _island and absf(wx) < 22.0 and wz >= -14.4 and wz <= 6.1 and _island.has_method("_stream_center_x"):
		var cx: float = float(_island.call("_stream_center_x", wz))
		var sw: float = float(_island.call("_stream_width", wz)) * 0.86
		if absf(wx - cx) <= sw:
			var wy: float = float(_island.call("_meadow_height", cx, wz)) - 0.255
			if wy > pos.y - 0.05:
				pos.y = wy
				n = Vector3.UP
				is_water = true

	# Lift underwater pool basin hits on Hotspring Island directly onto the thermal pool water discs
	var hs_dx := wx - HOTSPRING_CENTER.x
	var hs_dz := wz - HOTSPRING_CENTER.z
	if hs_dx * hs_dx + hs_dz * hs_dz < 900.0:
		for pi in range(HOTSPRING_POOLS.size()):
			var pool: Vector3 = HOTSPRING_POOLS[pi]
			var pd := Vector2(hs_dx - pool.x, hs_dz - pool.y).length()
			if pd <= pool.z:
				var py := _hotspring_pool_ys[pi] if pi < _hotspring_pool_ys.size() else (HOTSPRING_CENTER.y + 0.56)
				if py > pos.y - 0.05:
					pos.y = py
					n = Vector3.UP
					is_water = true
				break

	return {"position": pos, "normal": n, "is_water": is_water}

func _tick_ripples(dt: float, focus_pos: Vector3) -> void:
	if not _ripples_mmi or not _ripples_mm or not _splashes_mmi or not _splashes_mm:
		return
	var space := get_world_3d().direct_space_state if is_inside_tree() else null
	_ripples_mmi.visible = true
	_splashes_mmi.visible = true
	var hidden_xf := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.001), Vector3(0.0, -500.0, 0.0))
	var raycasts_used := 0
	var start_idx := _ripple_cursor
	_ripple_cursor = (_ripple_cursor + MAX_RAYCASTS_PER_FRAME) % RIPPLE_COUNT

	for step in range(RIPPLE_COUNT):
		var i := (start_idx + step) % RIPPLE_COUNT
		var r: Dictionary = _ripples[i]
		var alive := bool(r["alive"])
		var age := float(r["age"]) + dt
		var life := float(r["life"])
		if not alive or age >= life:
			if raycasts_used < MAX_RAYCASTS_PER_FRAME:
				raycasts_used += 1
				var ang := _rng.randf() * TAU
				var dist := 0.9 + sqrt(_rng.randf()) * 11.0
				var wx := focus_pos.x + cos(ang) * dist
				var wz := focus_pos.z + sin(ang) * dist
				var hit := _raycast_landing(space, wx, wz, focus_pos.y)
				if not hit.is_empty():
					var hp: Vector3 = hit["position"]
					var hn: Vector3 = (hit["normal"] as Vector3).normalized()
					var is_water := bool(hit.get("is_water", false))
					r["alive"] = true
					r["hidden"] = false
					r["crown_hidden"] = false
					r["is_water"] = is_water
					r["pos"] = hp + hn * (0.022 if is_water else 0.016)
					r["normal"] = hn
					r["basis"] = _basis_from_normal(hn)
					r["up_basis"] = _up_basis_from_normal(hn)
					r["age"] = 0.0
					r["life"] = _rng.randf_range(0.32, 0.48) if is_water else _rng.randf_range(0.24, 0.38)
					r["max_r"] = _rng.randf_range(0.14, 0.25) if is_water else _rng.randf_range(0.08, 0.15)
					age = 0.0
					life = float(r["life"])
					alive = true
				else:
					r["alive"] = false
					r["age"] = 0.0
					alive = false
			else:
				r["alive"] = false
				r["age"] = 0.0
				alive = false
			if not alive:
				if not bool(r.get("hidden", false)):
					r["hidden"] = true
					r["crown_hidden"] = true
					_ripples_mm.set_instance_transform(i, hidden_xf)
					_ripples_mm.set_instance_color(i, Color(1, 1, 1, 0))
					_splashes_mm.set_instance_transform(i, hidden_xf)
					_splashes_mm.set_instance_color(i, Color(1, 1, 1, 0))
				continue

		r["age"] = age
		var u := clampf(age / maxf(life, 0.05), 0.0, 1.0)
		var pos: Vector3 = r["pos"]
		var n_vec: Vector3 = r["normal"]
		var ring_b: Basis = r["basis"]
		var up_b: Basis = r.get("up_basis", Basis.IDENTITY)
		var is_water := bool(r.get("is_water", false))

		# 1. Flush surface-normal ripple ring (explicit local-axis scale so zero global-axis shear/stretch!)
		var rad := lerpf(0.028, float(r["max_r"]), 1.0 - pow(1.0 - u, 2.0))
		var base_a := 0.62 if is_water else 0.44
		var ring_a := (1.0 - smoothstep(0.14, 1.0, u)) * smoothstep(0.0, 0.10, u) * intensity * base_a
		var ring_xf_basis := Basis(ring_b.x * rad, ring_b.y * rad, ring_b.z)
		r["last_basis"] = ring_xf_basis
		_ripples_mm.set_instance_transform(i, Transform3D(ring_xf_basis, pos))
		_ripples_mm.set_instance_color(i, Color(0.92, 0.97, 1.0, ring_a))

		# 2. Brief delicate hollow impact splash crown right at touchdown (u in [0..0.38])
		if u < 0.38:
			r["crown_hidden"] = false
			var su := u / 0.38
			var crown_h := sin(su * PI) * (1.10 if is_water else 0.85)
			var crown_w := lerpf(0.55, 1.18, su)
			var crown_a := sin(su * PI) * intensity * (0.50 if is_water else 0.36)
			var ch := maxf(0.05, crown_h)
			var crown_xf_basis := Basis(up_b.x * crown_w, up_b.y * ch, up_b.z * crown_w)
			_splashes_mm.set_instance_transform(i, Transform3D(crown_xf_basis, pos + n_vec * (0.020 * crown_h)))
			_splashes_mm.set_instance_color(i, Color(0.95, 0.99, 1.0, crown_a))
		elif not bool(r.get("crown_hidden", false)):
			r["crown_hidden"] = true
			_splashes_mm.set_instance_transform(i, hidden_xf)
			_splashes_mm.set_instance_color(i, Color(1, 1, 1, 0))
