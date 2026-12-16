extends RefCounted

const ViewObstacle := preload("res://scripts/scenery/view_obstacle.gd")
const Batch := preload("res://scripts/scenery/paint_batch.gd")
const SUN := Vector3(-0.56, 0.72, 0.41)
var rng := RandomNumberGenerator.new()
var wood: Batch
var canopy: Batch
var shade := Batch.new()

func build(land: Node3D, timber: Material, foliage: Material) -> Array[ViewObstacle]:
	var obstacles: Array[ViewObstacle] = []
	rng.seed = 22855
	# Leave a band of open sky above the creek and a clear sight line to the post office.
	var grove := [
		Vector3(9.14, 1.16, 1.59), Vector3(4.47, 0.69, -9.62),
		Vector3(6.65, 0.98, -12.06), Vector3(8.61, 1.11, -13.80),
		Vector3(15.83, 1.03, -12.30), Vector3(17.67, 1.10, -9.92),
		Vector3(17.46, 0.82, -7.12), Vector3(17.86, 0.82, -3.9),
		Vector3(-1.55, 0.63, -9.12), Vector3(-2.34, 0.79, -12.1),
		Vector3(5.31, 0.72, -14.14)
	]
	for i in grove.size():
		var spec: Vector3 = grove[i]
		var pos := Vector3(spec.x, land.get_surface_height(spec.x, spec.z) - 0.09, spec.z)
		# Cull each crown independently as the view turns away from the orchard.
		var tree := Node3D.new()
		tree.name = "OrchardTree%d" % i
		land.add_child(tree)
		canopy = Batch.new()
		wood = Batch.new()
		_tree(land, pos, spec.y, i == 0)
		canopy.finish(tree, "SummerCanopy", foliage, false)
		wood.finish(tree, "Branches", timber)
		# A trunk crossing the player should take its crown with it.
		obstacles.append(ViewObstacle.new(tree, pos + Vector3.UP * 1.45 * spec.y, Vector3(0.81, 1.72, 0.81) * spec.y))
	var shadow := shade.finish(land, "OrchardShade", foliage)
	if shadow:
		shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	_build_meadow_undergrowth(land, grove)
	return obstacles

func _tree_collider(land: Node3D, root: Vector3, sc: float) -> void:
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = 0.235 * sc
	cs.height = 1.9 * sc
	col.shape = cs
	col.position.y = cs.height * 0.5
	body.add_child(col)
	body.position = root
	land.add_child(body)

func _is_meadow_prop_clear(land: Node3D, x: float, z: float, grove: Array, pad: float = 0.0) -> bool:
	var v := Vector2(x, z)
	# Exclude Post Office, Cottage West, Cottage East
	if v.distance_to(Vector2(12.2, -11.4)) < 4.2 + pad:
		return false
	if v.distance_to(Vector2(7.5, -8.64)) < 3.4 + pad:
		return false
	if v.distance_to(Vector2(15.57, -7.86)) < 3.4 + pad:
		return false
	# Exclude RedPostbox, EastLookout bench, AirshipDock, WoodenBridge
	if v.distance_to(Vector2(7.88, 1.33)) < 1.5 + pad:
		return false
	if v.distance_to(Vector2(15.28, 4.53)) < 2.2 + pad:
		return false
	if x < -9.8 and absf(z - 0.2) < 2.4 + pad:
		return false
	if absf(x - land._stream_center_x(z)) < 2.4 + pad and absf(z - 0.4) < 2.2 + pad:
		return false
	# Exclude OrchardFences segments
	for line in [[Vector2(10.36, -5.7), Vector2(13.83, -4.88)], [Vector2(14.67, -4.73), Vector2(16.24, -4.96)], [Vector2(5.21, -6.48), Vector2(7.68, -6.34)], [Vector2(14.05, -10.61), Vector2(16.71, -10.75)]]:
		if v.distance_to(Geometry2D.get_closest_point_to_segment(v, line[0], line[1])) < 0.85 + pad * 0.5:
			return false
	# Exclude OrchardTree0..10 trunks
	for spec in grove:
		if v.distance_to(Vector2(spec.x, spec.z)) < 1.35 + pad * 0.5:
			return false
	return true

func _build_meadow_undergrowth(land: Node3D, grove: Array) -> void:
	var bushes: Array[Dictionary] = []
	var boulders: Array[Dictionary] = []
	var flowers: Array[Dictionary] = []
	var u_rng := RandomNumberGenerator.new()
	u_rng.seed = 22899
	for _i in range(60):
		var x := u_rng.randf_range(-11.5, 18.2)
		var z := u_rng.randf_range(-13.8, 12.2)
		if land._island_sdf(x, z) > -0.05 or land._path_weight(x, z) > 0.22 or land._stream_depth(x, z) > 0.04:
			continue
		if not _is_meadow_prop_clear(land, x, z, grove, 0.35):
			continue
		var y: float = land.get_surface_height(x, z)
		if bushes.size() < 20 and u_rng.randf() < 0.45:
			bushes.append({"pos": Vector3(x, y - 0.06, z), "h": u_rng.randf_range(0.56, 0.96), "yaw": u_rng.randf_range(0.0, TAU), "xz_scale": u_rng.randf_range(0.92, 1.12)})
		elif boulders.size() < 12 and u_rng.randf() < 0.35:
			boulders.append({"pos": Vector3(x, y - 0.10, z), "h": u_rng.randf_range(0.58, 1.05), "yaw": u_rng.randf_range(0.0, TAU), "xz_scale": u_rng.randf_range(0.95, 1.22)})
	for _i in range(85):
		var x := u_rng.randf_range(-11.0, 17.8)
		var z := u_rng.randf_range(-13.2, 11.8)
		if land._island_sdf(x, z) > -0.05 or land._path_weight(x, z) > 0.25 or land._stream_depth(x, z) > 0.04:
			continue
		if not _is_meadow_prop_clear(land, x, z, grove, 0.0):
			continue
		var y: float = land.get_surface_height(x, z)
		flowers.append({"pos": Vector3(x, y - 0.03, z), "h": u_rng.randf_range(0.26, 0.46), "yaw": u_rng.randf_range(0.0, TAU), "xz_scale": u_rng.randf_range(0.95, 1.18)})
		if flowers.size() >= 34:
			break
	NatureBatchHelper.build_multimesh_batch(land, "MeadowStyledBushes", "res://assets/models/nature/flowering_bush.glb", bushes, 0.28, 1, false, false)
	NatureBatchHelper.build_multimesh_batch(land, "MeadowStyledBoulders", "res://assets/models/nature/mossy_boulder_cluster.glb", boulders, 0.0, 0, false, false)
	NatureBatchHelper.build_multimesh_batch(land, "MeadowStyledWildflowers", "res://assets/models/nature/wildflower_patch.glb", flowers, 0.34, 1, false, false)

func _tree(land: Node3D, root: Vector3, sc: float, hero: bool) -> void:
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = 0.235 * sc
	cs.height = 1.9 * sc
	col.shape = cs
	col.position.y = cs.height * 0.5
	body.add_child(col)
	body.position = root
	land.add_child(body)
	var bark := Color("775949").lerp(Color("635065"),rng.randf()*0.6)
	var lean := Vector3(0.34 if hero else rng.randf_range(-0.34,0.34),0, rng.randf_range(-0.16,0.16))
	var knee := root + (Vector3.UP*0.66 + lean*0.19)*sc
	var fork := root + (Vector3.UP*1.57 + lean)*sc
	var tip := fork + Vector3(-0.11,1.26,0.02)*sc
	wood.pole(root, knee, 0.276*sc,0.175*sc,bark,10)
	wood.pole(knee, fork, 0.183*sc,0.148*sc,bark,9)
	wood.pole(fork, tip, 0.15*sc,0.065*sc,bark,8)
	for j in range(7):
		var dir := Vector3(cos(j*2.4),-0.135,sin(j*2.4))
		wood.pole(root+dir*0.56*sc, knee-dir*0.02,0.032*sc,0.13*sc,bark,6)
	var phase := rng.randf()*TAU
	var warmth := 0.92 if hero else rng.randf_range(0.13,0.83)
	# Each fork carries a different-sized spray, with a ragged skirt and sunlit upper tier.
	for i in range(10):
		var angle := phase+i*2.39996
		var dir := Vector3(cos(angle),0,sin(angle))
		var height := (2.32 + 0.105*i + rng.randf_range(-0.15,0.17))
		var reach := rng.randf_range(1.38,1.94) * (1.0 - 0.53*pow(i/10.0,2.0))
		if hero:
			height += 0.40 + dir.x * 0.24
			reach *= 1.19
		var end := root + (dir*reach + Vector3.UP*height+lean)*sc
		var start := knee.lerp(fork,0.68+i*0.05) if i < 5 else fork.lerp(tip,(i-4)*0.136)
		var elbow := start.lerp(end,0.55) + (Vector3.DOWN*0.11 + dir*0.12)*sc
		wood.pole(start,elbow,0.085*sc,0.055*sc,bark)
		wood.pole(elbow,end,0.057*sc,0.022*sc,bark,6)
		var spur := elbow.lerp(end,0.89) + Vector3(dir.z*0.47,0.18,-dir.x*0.47)*sc
		wood.pole(elbow,spur,0.043*sc,0.014*sc,bark,5)
		var r := rng.randf_range(0.81,1.14) * sc
		_spray(end, r, warmth, (height-2.7)*0.21, hero)
		if i % 2 == 0:
			_spray(spur+Vector3.UP*0.14*sc,r*0.62,warmth,0.02,hero)
	_spray(tip+Vector3.UP*0.63*sc,1.09*sc,warmth,0.28,hero)

func _spray(center: Vector3, radius: float, warmth: float, tier: float, hero: bool) -> void:
	var dark := Color("185968").lerp(Color("27674c"),warmth)
	var mid := Color("328575").lerp(Color("65ae3f"),warmth)
	var light := Color("94ce5a").lerp(Color("d2e859"),warmth)
	var patches := 118 if hero else 77
	var shapes := Vector3(1.0, rng.randf_range(0.46,0.62), 0.90)
	var offset := rng.randf_range(-1.0,1.0)
	for j in range(patches):
		# Stratified points on an oblate, irregular volume.
		var up := (j+0.5)*2.0/patches-1.0
		var angle := j*2.39996 + offset
		var radial := sqrt(1.0-up*up)
		var n := Vector3(cos(angle)*radial,up,sin(angle)*radial)
		var v := n*shapes*radius * rng.randf_range(0.72,1.06)
		var p := center + v
		var exposure := clampf(0.38 + n.dot(SUN)*0.43 + up*0.24 + tier + rng.randf_range(-0.085,0.085),0.0,1.0)
		var tint := dark.lerp(mid,smoothstep(-0.1,0.57,exposure)).lerp(light,smoothstep(0.48,1.04,exposure))
		var scale := radius*rng.randf_range(0.17,0.30) * (0.85 if hero else 1.05)
		var base := p - n*scale*0.58
		for k in range(5):
			var a := k*1.2566+angle
			var tangent := Vector3(cos(a),sin(a)*0.65,sin(a)*0.52)
			var axis := (tangent + n*0.65 + Vector3.UP*0.17).normalized()
			var side := Vector3(-sin(a),cos(a)*0.72,cos(a)*0.42)*scale*0.40
			var col := tint.lerp(Color("fff49c"),maxf(0.0,exposure-0.70)*rng.randf()*0.95)
			# Keep all five tips and the seeded spray layout. Four broad diamonds
			# and a tapered accent take nine triangles instead of fifteen.
			var tip := base + axis * scale * rng.randf_range(0.84, 1.32)
			var middle := base.lerp(tip, 0.58)
			if k == 4:
				canopy.triangle(base - side * 0.92, base + side * 0.92, tip, col)
			else:
				var span := side * 1.25
				canopy.triangle(base, middle - span, middle + span, col)
				canopy.triangle(middle - span, tip, middle + span, col.lightened(0.038))
			# A broad pair of triangles casts the dappled shadow of all five leaves.
			if k == 0:
				var width := side * 1.72
				var start := base - axis * scale * 0.35
				var end := base + axis * scale * 1.12
				shade.quad(start - width, start + width, end + width, end - width, col)
