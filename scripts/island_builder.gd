extends Node3D
class_name IslandBuilder

const OPAQUE_FOLIAGE := preload("res://shaders/ghibli_foliage_opaque.gdshader")
const ViewObstacle := preload("res://scripts/scenery/view_obstacle.gd")
const SkyDetails := preload("res://scripts/scenery/sky_details.gd")
const WindRoute := preload("res://scripts/scenery/windmill_island/route.gd")
const ForestRoute := preload("res://scripts/scenery/emerald_forest/route.gd")
const EmeraldForest := preload("res://scripts/scenery/emerald_forest.gd")
const Woodwork := preload("res://scripts/scenery/woodwork.gd")
const ArchipelagoScript := preload("res://scripts/world/archipelago.gd")
const AirshipAssemblyScript := preload("res://scripts/entities/airship_assembly.gd")
const SkyBirdsScript := preload("res://scripts/life/sky_birds.gd")

var grass_material: ShaderMaterial
var sky_material: ShaderMaterial
var airship_node: Node3D
var airship_handles: Dictionary = {}
var mail_board_node: Node3D
var mail_board_marker: Node3D
var windmill_blades: Node3D
var seagulls: Array[Node3D] = []
var sky_birds: SkyBirdsScript
var _meadow_critters: Array[Dictionary] = []
var archipelago: ArchipelagoScript
var staged_build := false
var defer_archipelago_streaming := false
var airship_driven_externally := false

var _toon_shader: Shader
var _foliage_shader: Shader
var _building_forest := false
var _water_shader: Shader
var _cloud_shader: Shader
var _terrain_shader: Shader
var _grass_shader: Shader

var _obstacles: Array[ViewObstacle] = []
var _time: float = 0.0
var _airship_base_pos: Vector3 = Vector3.ZERO
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.seed = 20261214
	_toon_shader = load("res://shaders/ghibli_toon.gdshader")
	_foliage_shader = load("res://shaders/ghibli_foliage.gdshader")
	_water_shader = load("res://shaders/ghibli_water.gdshader")
	_cloud_shader = load("res://shaders/cloud_sea.gdshader")
	_terrain_shader = load("res://shaders/ghibli_terrain.gdshader")
	_grass_shader = load("res://shaders/ghibli_grass.gdshader")

	if staged_build:
		return
	_build_sky_and_sun()
	_build_island_terrain()
	_build_stream_and_waterfall()
	_build_bridge()
	_build_dock_and_airship()
	_build_postbox()
	_build_cottages()
	_register_core_obstacles()
	_build_trees_and_rocks()
	_build_grass_and_flowers()
	_build_distant_windmill_island()
	_build_emerald_forest_island()
	_build_seagulls()
	_setup_archipelago(false)

func _exit_tree() -> void:
	ModelStyleHelper.clear_caches()

func _register_core_obstacles() -> void:
	# Match actual modular airship local axes: width +/-4.5m (X), height +/-6.8m (Y), length +/-11.8m (Z).
	_obstacles.append(ViewObstacle.new(airship_node, Vector3(0.0, 2.0, -0.5), Vector3(4.5, 6.8, 11.8)))
	_obstacles.append(ViewObstacle.new(get_node("RedPostbox"), Vector3.UP * 0.78, Vector3(0.65, 1.15, 0.65)))

func add_view_obstacles(items: Array) -> void:
	for ob in items:
		if ob is ViewObstacle:
			_obstacles.append(ob)

func _setup_archipelago(stream_later: bool) -> void:
	if archipelago:
		return
	archipelago = ArchipelagoScript.new()
	add_child(archipelago)
	archipelago.setup(self, _water_shader)
	if not (stream_later and defer_archipelago_streaming):
		archipelago.begin_background_streaming()

func ensure_archipelago_ready() -> void:
	if archipelago and not archipelago.is_streaming_done():
		archipelago.build_all_sync()

func build_staged(on_progress: Callable = Callable()) -> void:
	var tree := get_tree()
	var total_steps := 16.0
	var done_steps := 0.0
	var report := func() -> void:
		done_steps += 1.0
		if on_progress.is_valid():
			on_progress.call(minf(done_steps / total_steps, 1.0))

	_build_sky_and_sun()
	report.call()
	if tree:
		await tree.process_frame

	await _build_island_terrain(tree, report)

	_build_stream_and_waterfall()
	_build_bridge()
	report.call()
	if tree:
		await tree.process_frame

	_build_dock_and_airship()
	_build_postbox()
	report.call()
	if tree:
		await tree.process_frame

	_build_cottages()
	_register_core_obstacles()
	report.call()
	if tree:
		await tree.process_frame

	_build_trees_and_rocks()
	report.call()
	if tree:
		await tree.process_frame

	await _build_grass_and_flowers_staged(tree, report)

	_build_distant_windmill_island()
	report.call()
	if tree:
		await tree.process_frame

	_build_emerald_forest_island()
	report.call()
	if tree:
		await tree.process_frame

	_build_seagulls()
	_setup_archipelago(true)
	report.call()
	if tree:
		await tree.process_frame

# --- Shared deterministic island geometry math ---

func _stream_center_x(z: float) -> float:
	# The spring winds through the orchard, straightening at the bridge.
	var bends := sin((z + 2.0) * 0.89) * smoothstep(1.0, 5.5, -z) * 0.88
	return -3.6 - z * 0.62 + sin(z * 0.22) * 1.15 - maxf(0.0, z - 2.0) * 0.85 + bends

func _island_sdf(x: float, z: float) -> float:
	var cx := (x - 3.0) / 16.2
	var cz := (z + 1.5 - maxf(0.0, z - 2.0) * 0.32) / 13.8
	var angle := atan2(cz, cx)
	var wobble := 0.08 * sin(angle * 3.0 + 0.7) + 0.05 * cos(angle * 5.0 - 0.4)
	var ridge := smoothstep(2.5, 13.0, x) * smoothstep(2.0, 11.0, -z) * 0.26
	var left_cut := (-12.4 - x + sin(z * 0.26) * 0.9 + maxf(0.0, z - 2.0) * 0.32) * 0.14
	return maxf(sqrt(cx * cx + cz * cz) - 1.0 - wobble - ridge, left_cut)

func _dist_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var denom := ab.length_squared()
	if denom < 0.0001:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / denom, 0.0, 1.0)
	return p.distance_to(a + ab * t)

# The normalized GLB faces +X before the house and model rotations (-28° and -76°).
const OFFICE := Vector2(12.2, -11.4)
const DOOR_YAW := -14.0 * PI / 180.0
const DOOR_OUT := Vector3(sin(DOOR_YAW), 0, cos(DOOR_YAW))
const STEP_Y := 4.49
var doorstep: Vector3
var post_office_spot: InteractableSpot

const ROAD := [
	Vector2(-12.4, 0.2), Vector2(-8.4, 0.12), Vector2(-6.4, 0.38), Vector2(-3.6, 0.2),
	Vector2(-1.4, 0.60), Vector2(0.8, 1.16), Vector2(2.2, 1.45), Vector2(4.7, 1.78),
	Vector2(7.0, 2.46), Vector2(9.8, 3.96), Vector2(12.4, 5.08), Vector2(15.2, 5.55)
]
const LANE := [
	Vector2(0.8, 1.16), Vector2(2.5, -0.45), Vector2(3.7, -2.6), Vector2(5.8, -3.9),
	Vector2(7.55, -4.6), Vector2(9.0, -5.9), Vector2(10.1, -8.4), Vector2(11.38, -8.34), Vector2(11.6, -9.8)
]

func _path_weight(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var min_d := WindRoute.approach(p)*1.26 if x < -5.8 and z < 0.5 else 20.0
	if x > 14.0 and z > 2.5 and z < 8.5:
		min_d = minf(min_d, ForestRoute.approach(p) * 1.18)
	for i in range(ROAD.size() - 1):
		min_d = minf(min_d, _dist_to_segment(p, ROAD[i], ROAD[i+1]))
	for i in range(LANE.size() - 1):
		min_d = minf(min_d, _dist_to_segment(p, LANE[i], LANE[i+1]) * 1.19)
	min_d += sin(x * 1.27 + z) * 0.046 + sin(z * 1.8 - x * 0.6) * 0.048
	return 1.0 - smoothstep(0.30, 1.06, min_d)

func _stream_width(z: float) -> float:
	return 1.54 + 0.21 * sin(z * 0.7) + 0.14 * cos(z * 1.37) + smoothstep(2.0, 5.0, z) * 0.42

func _stream_depth(x: float, z: float) -> float:
	if z < -15.0 or z > 7.6:
		return 0.0
	var d := (x - _stream_center_x(z)) / _stream_width(z)
	return maxf(0.0, 1.0 - d * d) * 0.76 * smoothstep(-15.0, -14.0, z)

func _meadow_height(x: float, z: float) -> float:
	var hill := clampf((x + 6.0) * 0.095 + (-z + 2.0) * 0.145, -0.4, 3.8)
	var rolling := sin(x * 0.16) * 0.28 + cos(z * 0.19) * 0.22
	rolling += smoothstep(2.0, 10.0, z) * (0.56 + 0.38 * sin(x * 0.49 + z * 0.32))
	rolling += smoothstep(2.0, 8.5, -z) * (0.21 * cos(x * 0.61 + z * 0.5) + 0.32)
	return 0.35 + hill + rolling

func get_surface_height(x: float, z: float) -> float:
	var sdf := _island_sdf(x, z)
	var y := _meadow_height(x, z) - _stream_depth(x, z)
	# Grade the short approach for both terrain meshes, including the ground below the step.
	var offset := Vector2(x, z) - OFFICE
	if offset.length_squared() < 36.0:
		var depth := offset.dot(Vector2(DOOR_OUT.x, DOOR_OUT.z))
		var side := absf(offset.dot(Vector2(DOOR_OUT.z, -DOOR_OUT.x)))
		var weight := smoothstep(0.3, 1.9, depth) * (1.0 - smoothstep(3.05, 5.15, depth))
		weight *= 1.0 - smoothstep(0.62, 2.12, side)
		y = lerpf(y, STEP_Y - 0.035 - maxf(depth - 2.55, 0.0) * 0.085, weight)
	if x < -5.5 and z < -5.0:
		y = WindRoute.bank(Vector2(x,z), y)
	if x > 15.2 and z > 2.0 and z < 8.2:
		y = ForestRoute.bank(Vector2(x, z), y)
	if sdf > -0.035:
		var drop := clampf((sdf + 0.035) / 0.175, 0.0, 1.0)
		y -= drop * drop * 13.5
	return y

# --- Helper material factories ---

func _make_toon(col: Color, shadow_tint: Color = Color(0.50, 0.74, 0.88), strength: float = 0.44) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _toon_shader
	m.set_shader_parameter("albedo_color", col)
	m.set_shader_parameter("shadow_tint", shadow_tint)
	m.set_shader_parameter("shadow_strength", strength)
	return m

# Seasons registers the original shader by path. Windmill pasture duplicates it
# before enabling reveal, and the forest also enables reveal on still timber.
func _paint(breeze := 0.0, shade := 1.0, seasonal_or_reveal := false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _foliage_shader if seasonal_or_reveal or _building_forest or breeze != 0.0 else OPAQUE_FOLIAGE
	m.set_shader_parameter("breeze", breeze)
	m.set_shader_parameter("shadow_mix", shade)
	return m

# --- World Lighting & Sky ---

func _build_sky_and_sun() -> void:
	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	sky_material = ShaderMaterial.new()
	sky_material.shader = _cloud_shader
	sky_material.set_shader_parameter("sky_painting", load("res://assets/sky/summer_clouds.png"))
	sky.sky_material = sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("bedefa")
	env.ambient_light_energy = 0.46
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.ssao_enabled = true
	env.ssao_radius = 0.82
	env.ssao_intensity = 1.4
	env.ssao_light_affect = 0.55
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 92.0
	env.fog_depth_end = 560.0
	env.fog_depth_curve = 1.35
	env.fog_density = 0.72
	env.fog_light_color = Color("a0d8fd")
	env.fog_sky_affect = 0.0
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color("fff9ec")
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	# Daylight drives the sun in _process, independently of the physics tick.
	sun.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	sun.shadow_bias = 0.035
	sun.shadow_normal_bias = 0.8
	sun.shadow_blur = 1.4
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_split_1 = 0.14
	sun.directional_shadow_split_2 = 0.32
	sun.directional_shadow_split_3 = 0.60
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_pancake_size = 24.0
	sun.directional_shadow_max_distance = 58.0
	sun.rotation_degrees = Vector3(-44.0, -52.0, 0.0)
	add_child(sun)

# --- Main Floating Island Terrain ---

# Synchronous builds omit the tree and never yield.
func _build_island_terrain(tree: SceneTree = null, report: Callable = Callable()) -> void:
	var nx := 176
	var nz := 164
	var min_x := -16.5
	var max_x := 22.5
	var min_z := -17.5
	var max_z := 19.0

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var grid_verts: Array[Vector3] = []
	var grid_cols: Array[Color] = []
	grid_verts.resize((nx + 1) * (nz + 1))
	grid_cols.resize((nx + 1) * (nz + 1))

	for iz in range(nz + 1):
		var tz := float(iz) / float(nz)
		var z := lerpf(min_z, max_z, tz)
		for ix in range(nx + 1):
			var tx := float(ix) / float(nx)
			var x := lerpf(min_x, max_x, tx)
			var y := get_surface_height(x, z)
			var idx := iz * (nx + 1) + ix
			grid_verts[idx] = Vector3(x, y, z)

			var sdf := _island_sdf(x, z)
			var cliff_w := smoothstep(-0.017, 0.066, sdf)
			var path_w := _path_weight(x, z)
			var bed_w := clampf(_stream_depth(x, z) * 1.8, 0.0, 1.0)
			grid_cols[idx] = Color(path_w, cliff_w, bed_w, 1.0)
		if tree and iz > 0 and iz % 41 == 0:
			if iz == 82:
				report.call()
			await tree.process_frame
	if tree:
		report.call()
		await tree.process_frame

	for iz in range(nz):
		for ix in range(nx):
			var i00 := iz * (nx + 1) + ix
			var i10 := i00 + 1
			var i01 := (iz + 1) * (nx + 1) + ix
			var i11 := i01 + 1

			if grid_verts[i00].y < -10.5 and grid_verts[i10].y < -10.5 and grid_verts[i01].y < -10.5 and grid_verts[i11].y < -10.5:
				continue

			st.set_color(grid_cols[i00]); st.add_vertex(grid_verts[i00])
			st.set_color(grid_cols[i10]); st.add_vertex(grid_verts[i10])
			st.set_color(grid_cols[i11]); st.add_vertex(grid_verts[i11])

			st.set_color(grid_cols[i00]); st.add_vertex(grid_verts[i00])
			st.set_color(grid_cols[i11]); st.add_vertex(grid_verts[i11])
			st.set_color(grid_cols[i01]); st.add_vertex(grid_verts[i01])
		if tree and iz > 0 and iz % 41 == 0:
			if iz == 82:
				report.call()
			await tree.process_frame

	st.index()
	st.generate_normals()
	var mesh := st.commit()

	var terrain_mi := MeshInstance3D.new()
	terrain_mi.name = "IslandTerrain"
	terrain_mi.mesh = mesh
	terrain_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var t_mat := ShaderMaterial.new()
	t_mat.shader = _terrain_shader
	terrain_mi.material_override = t_mat
	add_child(terrain_mi)
	if tree:
		report.call()
		await tree.process_frame

	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	body.set_collision_layer_value(2, true)
	col.shape = _terrain_collision(grid_verts, grid_cols, nx, nz)
	body.add_child(col)
	terrain_mi.add_child(body)

	var underside := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 14.5
	cone.bottom_radius = 2.0
	cone.height = 11.0
	cone.radial_segments = 14
	underside.mesh = cone
	underside.material_override = _make_toon(Color(0.76, 0.84, 0.91), Color(0.50, 0.64, 0.80), 0.55)
	underside.position = Vector3(2.2, -11.5, -1.2)
	add_child(underside)
	if tree:
		report.call()
		await tree.process_frame

# Reuse every second sample on each axis, including the graded bridge
# approaches and doorstep. Preserve the render mesh's diagonal and winding.
func _terrain_collision(grid: Array[Vector3], colors: Array[Color], nx: int, nz: int) -> ConcavePolygonShape3D:
	const STRIDE := 2
	var faces := PackedVector3Array()
	var row := (nx + 1) * STRIDE
	for z in range(0, nz, STRIDE):
		for x in range(0, nx, STRIDE):
			var i := z * (nx + 1) + x
			var a := grid[i]
			var b := grid[i + STRIDE]
			var c := grid[i + row + STRIDE]
			var d := grid[i + row]
			if a.y < -10.5 and b.y < -10.5 and c.y < -10.5 and d.y < -10.5:
				continue
			# At a curved creek bank, keep the original samples where linear
			# interpolation misses the surface. Both cells test shared edges alike.
			var right := i + STRIDE
			var below := i + row
			var far := below + STRIDE
			var center := (i + far) >> 1
			if colors[center].b + colors[i].b + colors[right].b + colors[far].b + colors[below].b > 0.0:
				var mid := grid[center]
				var corners: Array[int] = [i, right, far, below, i]
				var split := absf(mid.y - (a.y + c.y) * 0.5) > 0.02
				var rim := PackedVector3Array()
				for edge in 4:
					var u := corners[edge]
					var v := corners[edge + 1]
					rim.append(grid[u])
					var half := grid[(u + v) >> 1]
					if colors[u].b + colors[v].b > 0.0 and absf(half.y - (grid[u].y + grid[v].y) * 0.5) > 0.02:
						rim.append(half)
						split = true
				if split:
					for edge in rim.size():
						faces.append(rim[edge])
						faces.append(rim[(edge + 1) % rim.size()])
						faces.append(mid)
					continue
			faces.append(a)
			faces.append(b)
			faces.append(c)
			faces.append(a)
			faces.append(c)
			faces.append(d)
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	return shape

# --- Sparkling Turquoise Stream & Cliff Waterfall ---

func _build_stream_and_waterfall() -> void:
	# One ribbon follows the carved channel and folds out over the cliff.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var last := PackedVector3Array()
	var length := 0.0
	const MOUTH := 6.24
	const SECTIONS := 152
	const TAIL := 26
	const ACROSS := 8
	for i in range(SECTIONS + TAIL + 1):
		var z := lerpf(-14.55, MOUTH, minf(1.0, float(i) / SECTIONS))
		var x := _stream_center_x(z)
		var t := maxf(0.0, float(i-SECTIONS) / TAIL)
		var lip := smoothstep(4.5, MOUTH, z)
		var width := _stream_width(z) * 0.89
		var row := PackedVector3Array()
		for k in range(ACROSS+1):
			var u := (k * 2.0 / ACROSS - 1.0)
			var px := x + u*width*(1.0-lip*0.77)
			var pz := z + u*width*lip*0.62
			var y := _meadow_height(x,z) - 0.264 + u * 0.073 * (1.0-lip)
			y -= 0.17*lip + 11.0*t*t
			px -= 2.7*t + 0.58*lip
			pz += 1.28*t + 0.24*lip + 0.22*t*u
			row.append(Vector3(px,y,pz))
		var next_length := z+14.55 + t*(1.0 + 10.0*t)
		if not last.is_empty():
			for k in range(ACROSS):
				var left := float(k)/ACROSS
				var right := float(k+1)/ACROSS
				_water_vertex(st,last[k],left,length)
				_water_vertex(st,last[k+1],right,length)
				_water_vertex(st,row[k+1],right,next_length)
				_water_vertex(st,last[k],left,length)
				_water_vertex(st,row[k+1],right,next_length)
				_water_vertex(st,row[k],left,next_length)
		last = row
		length = next_length
	st.generate_normals()
	var stream := MeshInstance3D.new()
	stream.name = "ValleyStream"
	stream.mesh = st.commit()
	var water := ShaderMaterial.new()
	water.shader = _water_shader
	stream.material_override = water
	stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(stream)
	var mouth := Vector3(_stream_center_x(MOUTH)-0.66, _meadow_height(_stream_center_x(MOUTH),MOUTH)-0.47,MOUTH+0.32)
	SkyDetails.spray(self,mouth)
	SkyDetails.mist(self,mouth+Vector3(-2.33,-5.25,1.5),Vector2(5.5,3.8),0.57,4.7)

func _water_vertex(st: SurfaceTool, point: Vector3, u: float, v: float) -> void:
	st.set_uv(Vector2(u,v))
	st.add_vertex(point)

# --- Arched Wooden Bridge ---

func _build_bridge() -> void:
	var bz := 0.25
	var bx := _stream_center_x(bz)
	var span := 4.4
	var width := 2.05
	var yaw := deg_to_rad(-7.5)
	var end := Vector2(cos(yaw),-sin(yaw)) * span * 0.5
	var left := get_surface_height(bx-end.x, bz-end.y)
	var right := get_surface_height(bx+end.x, bz+end.y)
	var bank_y := (left+right)*0.5
	var grade := right-left

	var bridge := Node3D.new()
	bridge.name = "WoodenBridge"
	# Bury the ends of the collision surface in the sloping banks.
	bridge.position = Vector3(bx, bank_y - 0.161, bz)
	bridge.rotation.y = yaw
	add_child(bridge)

	var wood_mat := _make_toon(Color("e3b78a"))
	var dark_wood_mat := _make_toon(Color("daac81"))

	var plank_count := 13
	var arch_h := 0.505

	# Walkable planks + smooth collision segments
	var body := StaticBody3D.new()
	body.set_collision_layer_value(2, true)
	bridge.add_child(body)

	for i in range(plank_count):
		var t := float(i) / float(plank_count - 1)
		var px := lerpf(-span * 0.5, span * 0.5, t)
		var py := sin(t * PI) * arch_h + grade*(t-0.5)
		var slope := cos(t * PI) * (arch_h * PI / span) + grade/span

		var plank := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(span / float(plank_count-1) * 0.994, 0.14, width)
		plank.mesh = pm
		plank.material_override = wood_mat if i % 2 == 0 else dark_wood_mat
		plank.position = Vector3(px, py, 0.0)
		plank.rotation.z = atan(slope)
		bridge.add_child(plank)

		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(span / float(plank_count) * 1.12, 0.22, width)
		col.shape = box
		col.position = Vector3(px, py - 0.02, 0.0)
		col.rotation.z = atan(slope)
		body.add_child(col)

	Woodwork.bridge(bridge, _paint(), arch_h, grade)

# --- Wooden Airship Dock & Moored White-Red Airship ---

func _build_dock_and_airship() -> void:
	var dock_z := 0.2
	var dock_y := get_surface_height(-11.4, dock_z) + 0.06
	var dock := Node3D.new()
	dock.name = "AirshipDock"
	dock.position = Vector3(-13.6, dock_y, dock_z)
	add_child(dock)

	var dark_wood := _make_toon(Color("cfa27b"))
	EmeraldForest.Terrain.build_jetty_deck(dock, _paint(), false)
	for prop in dock.get_children():
		if prop.name.begins_with("Styled"):
			ModelStyleHelper.apply_distance_cull(prop, 85.0)

	# Walkable collider for dock
	var dock_body := StaticBody3D.new()
	var dock_col := CollisionShape3D.new()
	var dock_shape := BoxShape3D.new()
	dock_shape.size = Vector3(5.0, 0.24, 2.7)
	dock_col.shape = dock_shape
	dock_col.position = Vector3(0.15, -0.04, 0.0)
	dock_body.set_collision_layer_value(2, true)
	dock_body.add_child(dock_col)
	dock.add_child(dock_body)

	Woodwork.jetty(dock, _paint())

	# Place the shipwright's letter near the onshore entrance flagpost so the outer 2.5m of the pier
	# is completely unobstructed for boarding the moored Cloud Airship.
	var dock_spot := InteractableSpot.new()
	dock_spot.position = Vector3(1.55, 0.1, -0.78)
	dock_spot.interact_radius = 1.15
	dock_spot.bind_letter("dock", Vector3(0.05, 1.55, -0.25))
	dock.add_child(dock_spot)

	# Modular hero "Cloud White" airship (4K canvas envelope + 4K wooden gondola with built-in
	# stern railing, spinning twin propellers, warm cabin lanterns, turning helm & postal pennant)
	airship_node = Node3D.new()
	airship_node.name = "CloudAirship"
	_airship_base_pos = Vector3(-21.2, dock_y + 3.45, dock_z - 0.15)
	airship_node.position = _airship_base_pos
	airship_node.scale = Vector3.ONE
	airship_node.rotation_degrees = Vector3(0.0, 12.0, 0.0)
	add_child(airship_node)

	airship_handles = AirshipAssemblyScript.build(airship_node, _make_toon)
	if airship_node.get_child_count() > 0:
		return

	var hull_mat := _make_toon(Color(0.98, 0.99, 1.0), Color(0.68, 0.84, 0.96), 0.42)
	var stripe_mat := _make_toon(Color(0.90, 0.36, 0.30))
	var fin_mat := _make_toon(Color(0.24, 0.74, 0.62))
	var cabin_mat := _make_toon(Color(0.76, 0.56, 0.36))
	var window_mat := _make_toon(Color(0.72, 0.91, 0.99))

	# Main balloon envelope
	var hull := MeshInstance3D.new()
	var hull_m := SphereMesh.new()
	hull_m.radius = 1.65
	hull_m.height = 3.3
	hull.mesh = hull_m
	hull.scale = Vector3(1.65, 1.0, 1.0)
	hull.material_override = hull_mat
	airship_node.add_child(hull)

	# Crimson equatorial band
	var band := MeshInstance3D.new()
	var band_m := CylinderMesh.new()
	band_m.top_radius = 1.68
	band_m.bottom_radius = 1.68
	band_m.height = 0.42
	band.mesh = band_m
	band.scale = Vector3(1.63, 1.0, 1.0)
	band.material_override = stripe_mat
	airship_node.add_child(band)

	# 3 Mint-teal tail fins
	for angle_deg in [0.0, 115.0, -115.0]:
		var fin_pivot := Node3D.new()
		fin_pivot.position = Vector3(2.15, 0.0, 0.0)
		fin_pivot.rotation_degrees.x = angle_deg
		var fin := MeshInstance3D.new()
		var fm := BoxMesh.new()
		fm.size = Vector3(1.25, 0.95, 0.10)
		fin.mesh = fm
		fin.material_override = fin_mat
		fin.position = Vector3(0.35, 0.95, 0.0)
		fin.rotation_degrees.z = -18.0
		fin_pivot.add_child(fin)
		airship_node.add_child(fin_pivot)

	# Gondola boat cabin beneath hull
	var boat := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(2.1, 0.65, 1.15)
	boat.mesh = bm
	boat.material_override = cabin_mat
	boat.position = Vector3(-0.1, -2.15, 0.0)
	airship_node.add_child(boat)

	var cabin := MeshInstance3D.new()
	var cm2 := BoxMesh.new()
	cm2.size = Vector3(1.15, 0.62, 0.96)
	cabin.mesh = cm2
	cabin.material_override = hull_mat
	cabin.position = Vector3(-0.15, -1.62, 0.0)
	airship_node.add_child(cabin)

	var win := MeshInstance3D.new()
	var wm := BoxMesh.new()
	wm.size = Vector3(0.85, 0.34, 1.0)
	win.mesh = wm
	win.material_override = window_mat
	win.position = Vector3(-0.15, -1.62, 0.0)
	airship_node.add_child(win)

	# Suspension cables connecting hull to gondola
	for cx in [-0.75, 0.55]:
		for cz in [-0.46, 0.46]:
			var rope := MeshInstance3D.new()
			var rm := CylinderMesh.new()
			rm.top_radius = 0.025
			rm.bottom_radius = 0.025
			rm.height = 1.15
			rope.mesh = rm
			rope.material_override = dark_wood
			rope.position = Vector3(cx, -1.42, cz)
			airship_node.add_child(rope)

# --- Classic Red Postbox ---

func _build_postbox() -> void:
	var px := 7.88
	var pz := 1.33
	var py := get_surface_height(px, pz)
	var box_root := Node3D.new()
	box_root.name = "RedPostbox"
	box_root.position = Vector3(px, py, pz)
	box_root.rotation_degrees = Vector3(0.0, -24.0, 0.0)
	add_child(box_root)

	var postbox_glb := ModelStyleHelper.instantiate_styled_glb("res://assets/models/props/red_postbox.glb", 1.58, Color(0.50, 0.72, 0.86))
	if postbox_glb:
		postbox_glb.rotation_degrees.y = -90.0 # Face brass mail slot & winged-letter crest toward the village road
		box_root.add_child(postbox_glb)
	else:
		var stone_mat := _make_toon(Color(0.84, 0.87, 0.90))
		var red_mat := _make_toon(Color(0.88, 0.25, 0.22))
		var slot_mat := _make_toon(Color(0.18, 0.14, 0.16))

		var base := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.68, 0.24, 0.68)
		base.mesh = bm
		base.material_override = stone_mat
		base.position = Vector3(0.0, 0.12, 0.0)
		box_root.add_child(base)

		var pillar := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.26
		pm.bottom_radius = 0.28
		pm.height = 1.15
		pillar.mesh = pm
		pillar.material_override = red_mat
		pillar.position = Vector3(0.0, 0.78, 0.0)
		box_root.add_child(pillar)

		var cap := MeshInstance3D.new()
		var cm := SphereMesh.new()
		cm.radius = 0.31
		cm.height = 0.28
		cap.mesh = cm
		cap.material_override = red_mat
		cap.position = Vector3(0.0, 1.38, 0.0)
		box_root.add_child(cap)

		var slot := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.28, 0.07, 0.08)
		slot.mesh = sm
		slot.material_override = slot_mat
		slot.position = Vector3(0.0, 1.12, 0.26)
		box_root.add_child(slot)

	var spot := InteractableSpot.new()
	spot.bind_letter("mailbox", Vector3(0, 2.04, 0))
	box_root.add_child(spot)
	_build_mail_dispatch_board()

func _build_mail_dispatch_board() -> void:
	# Charming wooden dispatch noticeboard standing beside the village road from Post Office
	# toward RedPostbox, offering cross-island delivery batches & opening the Satchel/Stamp Album.
	var bx := 6.65
	var bz := -4.95
	var by := get_surface_height(bx, bz)
	mail_board_node = Node3D.new()
	mail_board_node.name = "MailDispatchBoard"
	mail_board_node.position = Vector3(bx, by, bz)
	mail_board_node.rotation_degrees = Vector3(0.0, -18.0, 0.0)
	add_child(mail_board_node)

	var gold_mat := _make_toon(Color("f3c962"))
	var seal_mat := _make_toon(Color("d64734"))

	var board_glb := ModelStyleHelper.instantiate_styled_glb("res://assets/models/props/mail_dispatch_board.glb", 1.92, Color(0.54, 0.68, 0.84))
	if board_glb:
		board_glb.name = "StyledMailDispatchBoard"
		board_glb.rotation_degrees.y = -90.0
		board_glb.position.y = -0.04
		mail_board_node.add_child(board_glb)
	else:
		var wood_mat := _make_toon(Color("93603c"))
		var cork_mat := _make_toon(Color("d7ae78"))
		var roof_mat := _make_toon(Color("cf5540"))
		var paper_mat := _make_toon(Color("fff6e2"))

		# Twin wooden posts
		for sx in [-0.56, 0.56]:
			var post := MeshInstance3D.new()
			var pm := CylinderMesh.new()
			pm.top_radius = 0.055
			pm.bottom_radius = 0.068
			pm.height = 1.72
			post.mesh = pm
			post.material_override = wood_mat
			post.position = Vector3(sx, 0.80, 0.0)
			mail_board_node.add_child(post)

		# Framed cork bulletin board
		var frame := MeshInstance3D.new()
		var fm := BoxMesh.new()
		fm.size = Vector3(1.26, 0.86, 0.11)
		frame.mesh = fm
		frame.material_override = wood_mat
		frame.position = Vector3(0.0, 1.24, 0.0)
		mail_board_node.add_child(frame)

		var cork := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = Vector3(1.12, 0.72, 0.13)
		cork.mesh = cm
		cork.material_override = cork_mat
		cork.position = Vector3(0.0, 1.24, 0.0)
		mail_board_node.add_child(cork)

		# 3 pinned cream envelopes with tiny crimson wax seals on front face
		for i in 3:
			var ex := -0.33 + float(i) * 0.33
			var ey := 1.28 - (0.06 if i == 1 else 0.0)
			var env := MeshInstance3D.new()
			var em := BoxMesh.new()
			em.size = Vector3(0.24, 0.17, 0.025)
			env.mesh = em
			env.material_override = paper_mat
			env.position = Vector3(ex, ey, 0.075)
			env.rotation_degrees.z = -5.0 + float(i) * 4.5
			mail_board_node.add_child(env)

			var wax := MeshInstance3D.new()
			var wm := SphereMesh.new()
			wm.radius = 0.028
			wm.height = 0.056
			wax.mesh = wm
			wax.material_override = seal_mat
			wax.position = Vector3(ex, ey, 0.092)
			mail_board_node.add_child(wax)

		# Little pitched postal-red rain awning above the board
		var roof := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(1.48, 0.12, 0.56)
		roof.mesh = rm
		roof.material_override = roof_mat
		roof.position = Vector3(0.0, 1.76, 0.02)
		roof.rotation_degrees.x = 12.0
		mail_board_node.add_child(roof)

	# Compact collider so player doesn't walk through the signposts
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var cs := BoxShape3D.new()
	cs.size = Vector3(1.26, 1.75, 0.32)
	col.shape = cs
	col.position = Vector3(0.0, 0.88, 0.0)
	body.add_child(col)
	mail_board_node.add_child(body)

	# Gently bobbing golden postal dispatch marker shown whenever a new batch of orders is ready
	mail_board_marker = Node3D.new()
	mail_board_marker.name = "DispatchBadge"
	mail_board_marker.position = Vector3(0.0, 2.34 if board_glb else 2.28, 0.0)
	mail_board_node.add_child(mail_board_marker)

	var badge := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.32, 0.22, 0.05)
	badge.mesh = bm
	badge.material_override = gold_mat
	badge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mail_board_marker.add_child(badge)

	var bseal := MeshInstance3D.new()
	var bsm := SphereMesh.new()
	bsm.radius = 0.052
	bsm.height = 0.104
	bseal.mesh = bsm
	bseal.material_override = seal_mat
	bseal.position = Vector3(0.0, 0.0, 0.032)
	bseal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mail_board_marker.add_child(bseal)

# --- Village Cottages on Upper-Right Hill ---

func _build_cottages() -> void:
	var cottage_specs := [
		{"pos": Vector2(7.50, -8.64), "yaw": -2.0, "scale": 0.73, "is_post": false},
		{"pos": OFFICE, "yaw": -28.0, "scale": 1.02, "is_post": true},
		{"pos": Vector2(15.57, -7.86), "yaw": -56.0, "scale": 0.78, "is_post": false},
	]
	for spec in cottage_specs:
		var p2: Vector2 = spec["pos"]
		var h := get_surface_height(p2.x, p2.y)
		_spawn_cottage(Vector3(p2.x, h - 0.15, p2.y), spec["yaw"], spec["scale"], spec["is_post"])

	Woodwork.garden(self,_paint())
	Woodwork.lookout(self,_paint())

func _spawn_cottage(pos: Vector3, yaw_deg: float, sc: float, is_post_office: bool) -> void:
	var root := Node3D.new()
	root.name = "PostOfficeCottage" if is_post_office else ("EastCottage" if pos.x > 12.2 else "WestCottage")
	root.position = pos
	root.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	root.scale = Vector3.ONE * sc
	add_child(root)

	var wall_mat := _make_toon(Color(0.97, 0.96, 0.92), Color(0.65, 0.80, 0.92), 0.38)
	var roof_mat := _make_toon(Color(0.88, 0.50, 0.34), Color(0.60, 0.38, 0.44), 0.45)
	var door_mat := _make_toon(Color(0.32, 0.64, 0.82) if is_post_office else Color(0.68, 0.46, 0.30))
	var win_mat := _make_toon(Color(0.62, 0.84, 0.96))
	var chimney_mat := _make_toon(Color(0.88, 0.86, 0.82))

	# Simple collider
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(3.15, 2.56, 3.94) if is_post_office else Vector3(3.80, 2.2, 2.78)
	col.shape = bs
	col.position = Vector3(0.0, 1.1, 0.0)
	body.add_child(col)
	root.add_child(body)

	var cottage_model: Node3D = null
	if is_post_office:
		cottage_model = ModelStyleHelper.instantiate_styled_glb("res://assets/models/buildings/post_office.glb", 4.1, Color(0.58, 0.76, 0.90))
		if cottage_model:
			cottage_model.rotation_degrees.y = -76.0
	else:
		var east := pos.x > 12.2
		var custom_path := "res://assets/models/buildings/cottage_east.glb" if east else "res://assets/models/buildings/cottage_west.glb"
		var custom_h := 4.35 if east else 4.45
		cottage_model = ModelStyleHelper.instantiate_styled_glb(custom_path, custom_h, Color(0.56, 0.75, 0.89))
		if cottage_model:
			cottage_model.rotation_degrees.y = -90.0 # Align source +X facade cleanly with local +Z lane
		else:
			cottage_model = ModelStyleHelper.instantiate_styled_glb("res://assets/models/buildings/post_office.glb", 4.1, Color(0.58, 0.76, 0.90))
			if cottage_model:
				cottage_model.rotation_degrees.y = -11.0 if east else 18.0
				var pigment := Color("59939c") if east else Color("e9924e")
				cottage_model.scale = Vector3(0.87, 0.94, 0.93) if east else Vector3(0.95, 0.85, 1.04)
				for mesh in cottage_model.find_children("*", "MeshInstance3D", true, false):
					for i in range(mesh.mesh.get_surface_count()):
						var painted := mesh.get_active_material(i) as ShaderMaterial
						if painted:
							painted.set_shader_parameter("roof_pigment", pigment)
	if cottage_model:
		root.add_child(cottage_model)
	else:
		# Main walls
		var walls := MeshInstance3D.new()
		var wm := BoxMesh.new()
		wm.size = Vector3(2.8, 1.9, 2.4)
		walls.mesh = wm
		walls.material_override = wall_mat
		walls.position = Vector3(0.0, 0.95, 0.0)
		root.add_child(walls)

		# Gabled terracotta roof (PrismMesh)
		var roof := MeshInstance3D.new()
		var rm := PrismMesh.new()
		rm.size = Vector3(3.35, 1.35, 2.85)
		roof.mesh = rm
		roof.material_override = roof_mat
		roof.position = Vector3(0.0, 2.52, 0.0)
		root.add_child(roof)

		# Chimney
		var chimney := MeshInstance3D.new()
		var chm := BoxMesh.new()
		chm.size = Vector3(0.45, 1.05, 0.45)
		chimney.mesh = chm
		chimney.material_override = chimney_mat
		chimney.position = Vector3(0.95, 2.85, -0.4)
		root.add_child(chimney)

		# Front Door
		var door := MeshInstance3D.new()
		var dm := BoxMesh.new()
		dm.size = Vector3(0.66, 1.12, 0.10)
		door.mesh = dm
		door.material_override = door_mat
		door.position = Vector3(-0.35, 0.56, 1.21)
		root.add_child(door)

		# Front Window
		var win := MeshInstance3D.new()
		var wim := BoxMesh.new()
		wim.size = Vector3(0.58, 0.58, 0.10)
		win.mesh = wim
		win.material_override = win_mat
		win.position = Vector3(0.62, 1.02, 1.21)
		root.add_child(win)

	var radii := Vector3(2.1, 2.55, 2.50) if is_post_office else Vector3(2.5, 2.35, 2.05)
	_obstacles.append(ViewObstacle.new(root, Vector3.UP * 1.72, radii))

	if is_post_office:
		# The original box covers the wall only. Match the visible red tread.
		var step := StaticBody3D.new()
		step.name = "PostOfficeStep"
		step.rotation.y = DOOR_YAW
		step.position = Vector3(pos.x, STEP_Y - 0.09, pos.z) + DOOR_OUT * 2.26
		var shape := BoxShape3D.new()
		shape.size = Vector3(1.22, 0.18, 0.60)
		var tread := CollisionShape3D.new()
		tread.shape = shape
		step.add_child(tread)
		add_child(step)
		doorstep = step.position + Vector3.UP * 0.09 + DOOR_OUT * 0.17
		var spot := InteractableSpot.new()
		post_office_spot = spot
		spot.position = root.to_local(doorstep)
		spot.bind_letter("office", Vector3(0.66, 2.03, 0.02))
		root.add_child(spot)

func update_sightline(focus: Vector3, camera: Vector3, skip_airship: bool = false) -> void:
	RenderingServer.global_shader_parameter_set("postman_focus", focus)
	for obstacle in _obstacles:
		if skip_airship and obstacle.matches(airship_node):
			obstacle.reset()
		else:
			obstacle.update(focus, camera)

# --- Lush Ghibli Trees & Rounded Boulders ---

func _build_trees_and_rocks() -> void:
	var grove := preload("res://scripts/scenery/grove.gd").new()
	var canopy := _paint(0.80, 0.46)
	var timber := _paint(0.0, 1.0, true)
	canopy.set_shader_parameter("reveal_player", true)
	timber.set_shader_parameter("reveal_player", true)
	_obstacles.append_array(grove.build(self, timber, canopy))

# --- MultiMesh Wind-Waving Grass & Wildflowers ---

func _build_grass_and_flowers() -> void:
	# Fine 3-blade painterly grass tuft mesh
	var gst := SurfaceTool.new()
	gst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blade_defs := [
		{"ox": 0.14, "oz": 0.13, "ang": 14.0, "w": 0.038, "h": 0.26},
		{"ox": -0.15, "oz": -0.1, "ang": 170.0, "w": 0.041, "h": 0.21},
		{"ox": -0.09, "oz": 0.04, "ang": 10.0, "w": 0.065, "h": 0.32},
		{"ox": 0.08, "oz": -0.05, "ang": 68.0, "w": 0.060, "h": 0.28},
		{"ox": 0.01, "oz": 0.08, "ang": 130.0, "w": 0.055, "h": 0.25},
	]
	for bd in blade_defs:
		var rad: float = deg_to_rad(float(bd["ang"]))
		var bw: float = float(bd["w"])
		var dx: float = cos(rad) * bw
		var dz: float = sin(rad) * bw
		var ox: float = bd["ox"]
		var oz: float = bd["oz"]
		var h: float = bd["h"]
		var bl := Vector3(ox - dx, 0.0, oz - dz)
		var br := Vector3(ox + dx, 0.0, oz + dz)
		var tip := Vector3(ox + 0.035, h, oz + 0.018)
		gst.set_uv(Vector2(0.0, 1.0)); gst.add_vertex(bl)
		gst.set_uv(Vector2(1.0, 1.0)); gst.add_vertex(br)
		gst.set_uv(Vector2(0.5, 0.0)); gst.add_vertex(tip)
	var grass_mesh := gst.commit()

	grass_material = ShaderMaterial.new()
	grass_material.shader = _grass_shader

	var transforms: Array[Transform3D] = []
	for _i in range(33500):
		var x := _rng.randf_range(-13.5, 19.5)
		var z := _rng.randf_range(-15.5, 16.0)
		if _island_sdf(x, z) > -0.014:
			continue
		if _path_weight(x, z) > 0.43:
			continue
		if _stream_depth(x, z) > 0.06:
			continue
		var y := get_surface_height(x, z)
		var sc := _rng.randf_range(0.52, 1.10) * (0.93 + 0.22 * sin(x * 1.5 + z * 2.3))
		var basis := Basis.from_euler(Vector3(0.0, _rng.randf_range(0.0, TAU), 0.0)).scaled(Vector3(sc, sc, sc))
		if x < -6.5 and z < -6.0 and Vector2(x,z).distance_to(Geometry2D.get_closest_point_to_segment(Vector2(x,z), WindRoute.START, WindRoute.END)) < 1.52:
			continue
		if x > 15.5 and z > 2.5 and z < 8.0 and Vector2(x,z).distance_to(Geometry2D.get_closest_point_to_segment(Vector2(x,z), ForestRoute.START, ForestRoute.END)) < 1.62:
			continue
		transforms.append(Transform3D(basis, Vector3(x, y - 0.03, z)))

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = grass_mesh
	mm.instance_count = transforms.size()
	for i in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "WindGrassField"
	mmi.multimesh = mm
	mmi.material_override = grass_material
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = 58.0
	add_child(mmi)

	var riverside := preload("res://scripts/scenery/waterside.gd").new()
	riverside.build(self, _paint(0.0, 1.0, true), _paint(0.34, 0.79))

func _build_grass_and_flowers_staged(tree: SceneTree, report: Callable) -> void:
	var gst := SurfaceTool.new()
	gst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blade_defs := [
		{"ox": 0.14, "oz": 0.13, "ang": 14.0, "w": 0.038, "h": 0.26},
		{"ox": -0.15, "oz": -0.1, "ang": 170.0, "w": 0.041, "h": 0.21},
		{"ox": -0.09, "oz": 0.04, "ang": 10.0, "w": 0.065, "h": 0.32},
		{"ox": 0.08, "oz": -0.05, "ang": 68.0, "w": 0.060, "h": 0.28},
		{"ox": 0.01, "oz": 0.08, "ang": 130.0, "w": 0.055, "h": 0.25},
	]
	for bd in blade_defs:
		var rad: float = deg_to_rad(float(bd["ang"]))
		var bw: float = float(bd["w"])
		var dx: float = cos(rad) * bw
		var dz: float = sin(rad) * bw
		var ox: float = bd["ox"]
		var oz: float = bd["oz"]
		var h: float = bd["h"]
		var bl := Vector3(ox - dx, 0.0, oz - dz)
		var br := Vector3(ox + dx, 0.0, oz + dz)
		var tip := Vector3(ox + 0.035, h, oz + 0.018)
		gst.set_uv(Vector2(0.0, 1.0)); gst.add_vertex(bl)
		gst.set_uv(Vector2(1.0, 1.0)); gst.add_vertex(br)
		gst.set_uv(Vector2(0.5, 0.0)); gst.add_vertex(tip)
	var grass_mesh := gst.commit()

	grass_material = ShaderMaterial.new()
	grass_material.shader = _grass_shader

	var transforms: Array[Transform3D] = []
	for i in range(33500):
		var x := _rng.randf_range(-13.5, 19.5)
		var z := _rng.randf_range(-15.5, 16.0)
		if _island_sdf(x, z) > -0.014:
			continue
		if _path_weight(x, z) > 0.43:
			continue
		if _stream_depth(x, z) > 0.06:
			continue
		var y := get_surface_height(x, z)
		var sc := _rng.randf_range(0.52, 1.10) * (0.93 + 0.22 * sin(x * 1.5 + z * 2.3))
		var basis := Basis.from_euler(Vector3(0.0, _rng.randf_range(0.0, TAU), 0.0)).scaled(Vector3(sc, sc, sc))
		if x < -6.5 and z < -6.0 and Vector2(x,z).distance_to(Geometry2D.get_closest_point_to_segment(Vector2(x,z), WindRoute.START, WindRoute.END)) < 1.52:
			continue
		if x > 15.5 and z > 2.5 and z < 8.0 and Vector2(x,z).distance_to(Geometry2D.get_closest_point_to_segment(Vector2(x,z), ForestRoute.START, ForestRoute.END)) < 1.62:
			continue
		transforms.append(Transform3D(basis, Vector3(x, y - 0.03, z)))
		if tree and i > 0 and i % 6700 == 0:
			if i == 13400 or i == 26800:
				report.call()
			await tree.process_frame

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = grass_mesh
	mm.instance_count = transforms.size()
	for i in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "WindGrassField"
	mmi.multimesh = mm
	mmi.material_override = grass_material
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = 58.0
	add_child(mmi)
	if tree:
		await tree.process_frame

	var riverside := preload("res://scripts/scenery/waterside.gd").new()
	riverside.build(self, _paint(0.0, 1.0, true), _paint(0.34, 0.79))
	report.call()
	if tree:
		await tree.process_frame

# --- Farwind pasture and footbridge ---

func is_on_windmill_island(world_position: Vector3) -> bool:
	return WindRoute.contains(to_local(world_position))

func is_on_emerald_forest(world_position: Vector3) -> bool:
	return ForestRoute.contains(to_local(world_position))

func get_location_id(world_position: Vector3) -> StringName:
	if archipelago:
		var outer := archipelago.get_location_id(world_position)
		if outer != &"":
			return outer
	var local := to_local(world_position)
	if WindRoute.contains(local):
		return &"windmill"
	if ForestRoute.contains(local):
		return &"forest"
	return &"meadow"

func _build_emerald_forest_island() -> void:
	var forest := EmeraldForest.new()
	_building_forest = true
	_obstacles.append_array(forest.build(self, _water_shader))
	_building_forest = false

func _build_distant_windmill_island() -> void:
	var distant := preload("res://scripts/scenery/windmill.gd").new()
	windmill_blades = distant.build(self, _paint(0.0, 1.0, true))
	var island := windmill_blades.get_parent() as Node3D
	_obstacles.append(ViewObstacle.new(island.get_node("Tower"), Vector3.UP*2.45, Vector3(1.16,3.05,1.16)))
	_obstacles.append(ViewObstacle.new(windmill_blades, Vector3.ZERO, Vector3(2.75,2.75,0.24)))
	SkyDetails.mist(island,Vector3(-3.1,-3.14,4.0),Vector2(16.8,5.9),0.86,0.8)
	SkyDetails.mist(island,Vector3(4.45,-3.19,4.13),Vector2(14.9,6.05),0.87,8.14)
	SkyDetails.mist(island,Vector3(-8.1,-2.68,4.36),Vector2(13.4,3.72),0.70,3.84)

# --- Living Story-Driven Sky Birds & Meadow Wildlife ---

func _build_seagulls() -> void:
	sky_birds = SkyBirdsScript.new()
	add_child(sky_birds)
	sky_birds.setup(self)
	seagulls.clear()
	for child in sky_birds.get_children():
		if child is Node3D:
			seagulls.append(child as Node3D)
	_build_meadow_critters()

func _build_meadow_critters() -> void:
	_meadow_critters.clear()
	# 1. Three plump Post Office Carrier Pigeons near the office porch, postbox & plaza
	var pigeon_specs := [
		{"x": 4.95, "z": 0.45, "yaw": -35.0, "phase": 0.2},
		{"x": 7.18, "z": 1.72, "yaw": -110.0, "phase": 1.9},
		{"x": 1.65, "z": 1.38, "yaw": 58.0, "phase": 3.7},
	]
	for pi in range(pigeon_specs.size()):
		var px: float = float(pigeon_specs[pi]["x"])
		var pz: float = float(pigeon_specs[pi]["z"])
		var py := get_surface_height(px, pz)
		var pig := ModelStyleHelper.instantiate_styled_glb("res://assets/models/animals/carrier_pigeon.glb", 0.34, Color(0.54, 0.74, 0.88))
		if pig:
			ModelStyleHelper.apply_distance_cull(pig, 55.0)
			pig.name = "CarrierPigeon_%d" % pi
			var bp := Vector3(px, py + 0.005, pz)
			pig.position = bp
			pig.rotation_degrees.y = float(pigeon_specs[pi]["yaw"])
			add_child(pig)
			_meadow_critters.append({
				"node": pig,
				"kind": "pigeon",
				"base_pos": bp,
				"base_yaw": pig.rotation.y,
				"phase": float(pigeon_specs[pi]["phase"]),
			})

	# 2. Three gentle Wild Meadow Rabbits in sunny wildflower clearings (strictly off road & stream)
	var rabbit_specs := [
		{"x": 11.4, "z": 4.2, "yaw": -62.0, "phase": 0.12},
		{"x": 10.6, "z": 5.3, "yaw": 124.0, "phase": 0.56},
		{"x": -1.8, "z": 5.4, "yaw": 34.0, "phase": 0.84},
	]
	for ri in range(rabbit_specs.size()):
		var rx: float = float(rabbit_specs[ri]["x"])
		var rz: float = float(rabbit_specs[ri]["z"])
		var ry := get_surface_height(rx, rz)
		var rab := ModelStyleHelper.instantiate_styled_glb("res://assets/models/animals/meadow_rabbit.glb", 0.39, Color(0.56, 0.74, 0.86))
		if rab:
			ModelStyleHelper.apply_distance_cull(rab, 55.0)
			rab.name = "MeadowRabbit_%d" % ri
			var bp := Vector3(rx, ry - 0.005, rz)
			rab.position = bp
			rab.rotation_degrees.y = float(rabbit_specs[ri]["yaw"])
			add_child(rab)
			_meadow_critters.append({
				"node": rab,
				"kind": "rabbit",
				"base_pos": bp,
				"base_yaw": rab.rotation.y,
				"phase": float(rabbit_specs[ri]["phase"]),
			})

func _process(delta: float) -> void:
	_time += delta

	if airship_node and not airship_driven_externally:
		airship_node.position.y = _airship_base_pos.y + sin(_time * 1.35) * 0.34
		airship_node.rotation_degrees.z = sin(_time * 0.95) * 2.4

	if windmill_blades:
		windmill_blades.rotation.z -= delta * 0.31
	if mail_board_marker and mail_board_marker.visible:
		mail_board_marker.position.y = 2.28 + sin(_time * 2.6) * 0.10
		mail_board_marker.rotation.y = sin(_time * 1.4) * 0.35

	if sky_birds:
		var postman_node := get_tree().get_first_node_in_group("postman") as Node3D
		sky_birds.update_birds(delta, postman_node.global_position if postman_node else Vector3.ZERO, get_viewport().get_camera_3d())

	for c in _meadow_critters:
		var node := c.get("node") as Node3D
		if not is_instance_valid(node):
			continue
		var ph: float = float(c["phase"])
		var bp: Vector3 = c["base_pos"]
		var byaw: float = float(c["base_yaw"])
		if str(c["kind"]) == "pigeon":
			# Cooing head-bob, occasional quick ground peck & curious turn
			var peck_t := fposmod(_time * 0.55 + ph, 1.0)
			var peck := sin(((peck_t - 0.78) / 0.22) * PI) if peck_t > 0.78 else 0.0
			node.position = bp + Vector3(0.0, absf(sin(_time * 3.2 + ph)) * 0.008, 0.0)
			node.rotation.x = peck * 0.32 + sin(_time * 5.2 + ph) * 0.035
			node.rotation.y = byaw + sin(_time * 0.68 + ph * 1.3) * 0.48
		else:
			# Wild meadow rabbit pause -> nose sniff -> joyful little hop over wildflower grass
			var cyc := fposmod(_time * 0.38 + ph, 1.0)
			var hop := sin(((cyc - 0.74) / 0.26) * PI) if cyc > 0.74 else 0.0
			var step_off := sin(cyc * TAU) * 0.26
			var nx := bp.x + sin(byaw) * step_off
			var nz := bp.z + cos(byaw) * step_off
			var ny := get_surface_height(nx, nz) + maxf(0.0, hop) * 0.16
			node.position = Vector3(nx, ny, nz)
			node.rotation.x = -hop * 0.18 + sin(_time * 4.5 + ph) * 0.03
			node.rotation.y = byaw + sin(_time * 0.58 + ph) * 0.28
