extends RefCounted
const Route := preload("res://scripts/scenery/windmill_island/route.gd")
const Batch := preload("res://scripts/scenery/paint_batch.gd")
const OAK := Color("936149")
const PINE := Color("dfa976")
const FLOWERS := [Color("fff7d9"),Color("f37653"),Color("91cbff"),Color("ffd654")]
var rng := RandomNumberGenerator.new()
var detail := Batch.new()
var stems := Batch.new()

func build(island: Node3D, paint: Material) -> void:
	rng.seed = 45001
	_ground(island,paint)
	var body := StaticBody3D.new()
	body.name = "PastureWoodwork"
	island.add_child(body)
	_lane()
	_bench(body)
	_fence(body,Vector2(-7.7,1.0),Vector2(-3.3,1.0),4)
	_fence(body,Vector2(3.7,1.45),Vector2(8.1,1.45),4)
	_fence(body,Vector2(-7.3,5.1),Vector2(-4.6,6.48),3)
	_fence(body,Vector2(-4.6,6.48),Vector2(-1.9,7.15),3)
	_fields()
	_build_pasture_props_and_flock(island, body)
	_west_mooring_pier(island, body)
	detail.finish(island,"PastureDetails",paint)
	var breeze := paint.duplicate() as ShaderMaterial
	breeze.set_shader_parameter("breeze",0.69)
	breeze.set_shader_parameter("reveal_player",true)
	stems.finish(island,"BarleyAndCornflowers",breeze,false)

func _ground(island: Node3D, paint: Material) -> void:
	var meadow := Batch.new()
	var rock := Batch.new()
	const SECTORS := 72
	const RINGS := 22
	var last := Vector3.ZERO
	for i in range(SECTORS+1):
		var angle := TAU*(i%SECTORS)/SECTORS
		var edge := Vector2.from_angle(angle)*Route.RADII*Route.rim(angle)
		var v := Route.surface(edge)
		if i > 0:
			for j in RINGS:
				var t := float(j)/RINGS
				var u := float(j+1)/RINGS
				var p := Vector2(last.x,last.z)
				var a := Route.surface(p*t)
				var b := Route.surface(p*u)
				var c := Route.surface(edge*u)
				var d := Route.surface(edge*t)
				var tint := Color("8aba59").lerp(Color("c4d967"),0.48+0.22*sin(b.x*0.8+b.z)+0.17*cos(b.z))
				meadow.triangle(a,b,c,tint)
				if j > 0:
					meadow.triangle(a,c,d,tint)
			var toe := v*0.76-Vector3.UP*3.7
			var prev := last*0.76-Vector3.UP*3.7
			var stone := Color("adc2ce").lerp(Color("f5e4c7"),rng.randf())
			rock.quad(last,v,toe,prev,stone)
			rock.triangle(prev,toe,Vector3.DOWN*7.8,Color("86a8be"))
			rock.quad(last,v,v*1.012-Vector3.UP*0.24,last*1.012-Vector3.UP*0.24,Color("729a52"))
			if i%3 == 0:
				rock.pole(toe-Vector3.UP*rng.randf_range(0.1,1.4),v*0.977-Vector3.UP*0.24,0.48,0.72,stone,6)
		last = v
	rock.finish(island,"Limestone",paint,false)
	var mesh := meadow.finish(island,"RollingMeadow",paint)
	var body := StaticBody3D.new()
	body.collision_layer = 3
	var col := CollisionShape3D.new()
	col.shape = mesh.mesh.create_trimesh_shape()
	body.add_child(col)
	mesh.add_child(body)

func _lane() -> void:
	for i in range(1,Route.LANE.size()):
		var a: Vector2 = Route.LANE[i-1]
		var b: Vector2 = Route.LANE[i]
		var axis := a.direction_to(b)
		var n := ceili(a.distance_to(b)/0.44)
		for j in n:
			for side: float in [-1,1]:
				var p := a.lerp(b,(j+0.5)/n)+axis.orthogonal()*side*0.28
				var tint := Color("d5bd96").lerp(Color("fff0c7"),rng.randf())
				var center := Route.surface(p)+Vector3.UP*0.042
				for k in 7:
					var l := Vector2.from_angle(TAU*k/7)
					var r := Vector2.from_angle(TAU*(k+1)/7)
					var v := p+axis*l.x*0.23+axis.orthogonal()*l.y*0.31
					var w := p+axis*r.x*0.23+axis.orthogonal()*r.y*0.31
					detail.triangle(center,Route.surface(v)+Vector3.UP*0.019,Route.surface(w)+Vector3.UP*0.019,tint)

func _fence(body: StaticBody3D, a: Vector2, b: Vector2, count: int) -> void:
	var last := Vector3.ZERO
	for i in count+1:
		var p := Route.surface(a.lerp(b,float(i)/count))
		detail.box(p+Vector3.UP*0.39,Vector3(0.12,1.04,0.12),OAK)
		if i > 0:
			var axis := last.direction_to(p)
			var side := axis.cross(Vector3.UP).normalized()
			var basis := Basis(axis,side.cross(axis),side)
			var mid := last.lerp(p,0.5)
			for h in [0.31,0.66]:
				detail.box(mid+Vector3.UP*h,Vector3(last.distance_to(p),0.127,0.075),PINE,basis)
			Route.box(body,mid+Vector3.UP*0.42,Vector3(last.distance_to(p)+0.14,1.06,0.18),basis)
		last = p

func _bench(body: StaticBody3D) -> void:
	var p := Route.surface(Route.BENCH)
	var bench_glb := ModelStyleHelper.instantiate_styled_glb("res://assets/models/props/scenic_bench.glb", 1.06, Color(0.52, 0.72, 0.86))
	var letter := p + Vector3(0.16, 0.506, 0.04)
	var cup := p + Vector3(0.45, 0.500, 0.0)
	if bench_glb:
		bench_glb.name = "CliffBenchModel"
		bench_glb.position = p - Vector3.UP * 0.02
		bench_glb.rotation_degrees.y = -90.0
		bench_glb.scale = Vector3(1.22, 1.0, 1.0)
		body.add_child(bench_glb)
		Route.box(body, p + Vector3(0.0, 0.25, 0.02), Vector3(1.36, 0.52, 0.78))
		Route.box(body, p + Vector3(0.0, 0.78, -0.30), Vector3(1.36, 0.56, 0.22))
	else:
		for x in [-0.81,0.81]:
			for z in [-0.22,0.22]:
				detail.box(p+Vector3(x,0.17,z),Vector3(0.11,0.62,0.11),OAK)
			detail.box(p+Vector3(x,0.69,-0.24),Vector3(0.10,0.72,0.09),OAK)
		for i in 3:
			detail.box(p+Vector3(0,0.45,i*0.19-0.19),Vector3(2.06,0.08,0.17),PINE)
		for i in 2:
			detail.box(p+Vector3(0,0.75+i*0.20,-0.23),Vector3(2.06,0.16,0.08),PINE)
		Route.box(body,p+Vector3.UP*0.25,Vector3(2.06,0.52,0.57))
		Route.box(body,p+Vector3(0,0.76,-0.23),Vector3(2.06,0.55,0.09))
		letter = p + Vector3(0.46, 0.525, 0.02)
		cup = p + Vector3(0.78, 0.514, -0.025)
	detail.box(letter,Vector3(0.32,0.02,0.21),Color("fff3d1"))
	detail.pole(letter,letter+Vector3.UP*0.024,0.04,0.04,Color("c34b37"))
	# A pressed ear of barley across the envelope, and the promised tea.
	var grain := letter+Vector3(-0.12,0.018,-0.075)
	detail.pole(grain,grain+Vector3(0.24,0,0.12),0.005,0.005,Color("c48b37"),5)
	for i in 6:
		var seed := grain+Vector3(0.11+i*0.018,0.005,0.055+i*0.009)
		var offset := Vector3(0.03,0.003,0.038) if i%2 else Vector3(0.042,0.003,-0.007)
		detail.leaf(seed,seed+offset,offset.cross(Vector3.UP)*0.26,Color("ffc957"))
	detail.pole(cup,cup+Vector3.UP*0.165,0.076,0.098,Color("fdf1d8"),12)
	detail.pole(cup+Vector3.UP*0.09,cup+Vector3.UP*0.12,0.092,0.096,Color("438daa"),12)
	detail.pole(cup+Vector3.UP*0.165,cup+Vector3.UP*0.168,0.083,0.083,Color("b76421"),12)
	var spot := InteractableSpot.new()
	spot.name = "BenchLetter"
	spot.position = letter
	spot.interact_radius = 1.85
	spot.bind_letter("bench", Vector3(0, 1.04, 0))
	body.add_child(spot)

func _fields() -> void:
	for i in 4600:
		var v := Vector2(rng.randf_range(-10,10),rng.randf_range(-8,8))
		if (v/Route.RADII).length() > 0.91 or v.length() < 1.55 or v.distance_to(Route.BENCH)<1.35:
			continue
		var clear := true
		for j in range(1,Route.LANE.size()):
			if v.distance_to(Geometry2D.get_closest_point_to_segment(v,Route.LANE[j-1],Route.LANE[j])) < 0.88:
				clear = false
				break
		if not clear:
			continue
		var p := Route.surface(v)-Vector3.UP*0.055
		var wheat := absf(v.x)>2.3 and absf(v.x)<8.35 and v.y < 0.65 and v.y > -5.25+0.43*sin(v.x)
		var h := rng.randf_range(0.48,0.78) if wheat else rng.randf_range(0.15,0.36)
		var top := p+Vector3(0.085,h,0.02)
		var side := Vector3(0.022,0,0.025)
		var gold := Color("d99734").lerp(Color("ffdf73"),rng.randf())
		var stem := gold if wheat else Color("7fb753")
		stems.triangle(p-side,p+side,top,stem)
		stems.triangle(p-side.rotated(Vector3.UP,PI/2),p+side.rotated(Vector3.UP,PI/2),top+Vector3.LEFT*0.13,stem)
		if wheat:
			stems.leaf(top-Vector3.UP*0.08,top+Vector3(0.06,0.14,0),side*1.7,gold.lightened(0.18))
			stems.leaf(p.lerp(top,0.4),top+Vector3(-0.2,-0.08,0.05),side,gold)
		elif sin(v.x*1.6)+cos(v.y*1.9)>0.62:
			var color: Color = FLOWERS[posmod(floori(v.x*0.6)+floori(v.y*0.42),4)]
			for k in 5:
				var ray := Vector3.RIGHT.rotated(Vector3.UP,k*TAU/5)
				stems.leaf(top,top+ray*0.081+Vector3.UP*0.035,ray.cross(Vector3.UP)*0.033,color)

func _build_pasture_props_and_flock(island: Node3D, body: StaticBody3D) -> void:
	# Cozy grazing flock of fluffy cloud-sheep in the northern/eastern barley pasture
	# (strictly clear of LANE, Tower, Bench, keeper patrol, and west cliff route).
	var sheep_specs := [
		{"pos": Vector2(-4.4, -2.1), "h": 0.94, "yaw": 35.0, "phase": 0.0},
		{"pos": Vector2(-3.5, -3.7), "h": 0.72, "yaw": 62.0, "phase": 1.6},
		{"pos": Vector2(5.4, -2.3), "h": 0.96, "yaw": -124.0, "phase": 3.1},
		{"pos": Vector2(6.6, -0.7), "h": 0.86, "yaw": -152.0, "phase": 4.7},
	]
	var flock := Node3D.new()
	flock.name = "FluffySheepFlock"
	island.add_child(flock)
	for i in range(sheep_specs.size()):
		var s: Dictionary = sheep_specs[i]
		var glb := ModelStyleHelper.instantiate_styled_glb("res://assets/models/props/fluffy_sheep.glb", float(s["h"]), Color(0.54, 0.74, 0.88))
		if not glb:
			continue
		var holder := Node3D.new()
		holder.name = "PastureSheep_%d" % i
		var sp := Route.surface(s["pos"])
		holder.position = sp - Vector3.UP * 0.055
		holder.rotation_degrees.y = float(s["yaw"])
		holder.set_meta("phase", float(s["phase"]))
		holder.set_meta("base_y", holder.position.y)
		holder.add_to_group("pasture_sheep")
		glb.rotation_degrees.y = -90.0
		holder.add_child(glb)
		var sheep_col_body := StaticBody3D.new()
		sheep_col_body.name = "SheepCollider"
		sheep_col_body.collision_layer = 1
		sheep_col_body.collision_mask = 0
		var sheep_col := CollisionShape3D.new()
		var sheep_cap := CapsuleShape3D.new()
		sheep_cap.radius = 0.34 * (float(s["h"]) / 0.90)
		sheep_cap.height = 0.80
		sheep_col.shape = sheep_cap
		sheep_col.position.y = 0.42
		sheep_col_body.add_child(sheep_col)
		holder.add_child(sheep_col_body)
		flock.add_child(holder)

	# Harvest farm wagon & flour sacks on the sunlit northeast pasture edge
	var wagon := ModelStyleHelper.instantiate_styled_glb("res://assets/models/props/windmill_wagon.glb", 1.44, Color(0.54, 0.74, 0.88))
	if wagon:
		wagon.name = "HarvestWagon"
		wagon.position = Route.surface(Vector2(3.6, -2.6)) - Vector3.UP * 0.12
		wagon.rotation_degrees.y = -48.0
		island.add_child(wagon)
		Route.box(body, wagon.position + Vector3.UP * 0.68, Vector3(1.86, 1.38, 2.04), Basis(Vector3.UP, deg_to_rad(-48.0)))

	# Golden tied wheat haystack tucking into the northwest barley patch
	var stack := ModelStyleHelper.instantiate_styled_glb("res://assets/models/props/golden_haystack.glb", 1.75, Color(0.56, 0.74, 0.86))
	if stack:
		stack.name = "PastureHaystack"
		stack.position = Route.surface(Vector2(-6.5, -3.8)) - Vector3.UP * 0.07
		stack.rotation_degrees.y = 24.0
		island.add_child(stack)
		var hay_col := CollisionShape3D.new()
		var hay_cyl := CylinderShape3D.new()
		hay_cyl.radius = 1.06
		hay_cyl.height = 1.70
		hay_col.shape = hay_cyl
		hay_col.position = stack.position + Vector3.UP * 0.82
		body.add_child(hay_col)

	# Styled 3D coastal pines, meadow oaks, flowering shrubs, mossy boulders, wildflowers & swaying grass!
	var n_rng := RandomNumberGenerator.new()
	n_rng.seed = 45099
	var pines: Array[Dictionary] = []
	var oaks: Array[Dictionary] = []
	var rim_trees := [
		[Vector2(-7.4, -5.0), 4.6, true],
		[Vector2(-5.2, -6.2), 4.8, false],
		[Vector2(-2.2, -6.4), 5.2, false],
		[Vector2(2.6, -6.2), 4.9, true],
		[Vector2(5.0, -5.8), 4.7, true],
		[Vector2(7.0, -4.4), 5.4, false],
		[Vector2(8.2, -0.4), 4.4, true],
		[Vector2(7.2, 3.6), 4.2, false],
		[Vector2(6.6, 4.8), 4.5, true],
		[Vector2(0.4, 7.0), 4.1, false],
		[Vector2(-8.0, -1.6), 4.5, true],
	]
	for tspec in rim_trees:
		var v: Vector2 = tspec[0]
		var t_pos := Route.surface(v) - Vector3.UP * 0.14
		var t_h := float(tspec[1])
		var entry := {
			"pos": t_pos,
			"h": t_h,
			"yaw": n_rng.randf_range(0.0, TAU),
			"xz_scale": n_rng.randf_range(0.92, 1.08),
		}
		if tspec[2]:
			pines.append(entry)
		else:
			oaks.append(entry)
		var tcol := CollisionShape3D.new()
		var tcyl := CylinderShape3D.new()
		tcyl.radius = clampf(0.065 * t_h, 0.26, 0.36)
		tcyl.height = 2.6
		tcol.shape = tcyl
		tcol.position = t_pos + Vector3.UP * 1.25
		body.add_child(tcol)

	var bushes: Array[Dictionary] = []
	var boulders: Array[Dictionary] = []
	var flowers: Array[Dictionary] = []
	var fences := [
		[Vector2(-7.7, 1.0), Vector2(-3.3, 1.0)],
		[Vector2(3.7, 1.45), Vector2(8.1, 1.45)],
		[Vector2(-7.3, 5.1), Vector2(-4.6, 6.48)],
		[Vector2(-4.6, 6.48), Vector2(-1.9, 7.15)],
	]
	for _i in range(220):
		var v := Vector2(n_rng.randf_range(-9.0, 9.0), n_rng.randf_range(-7.2, 6.8))
		if (v / Route.RADII).length() > 0.86 or v.length() < 2.6 or v.distance_to(Route.BENCH) < 2.2:
			continue
		# Keep the west cliff test path (z ~ 2.45, x < -1.5), west mooring pier, bridge landing & walking lane 100% clear!
		if v.x < -1.2 and absf(v.y - 2.45) < 1.65:
			continue
		if v.x < -5.8 and v.y > 2.6 and v.y < 5.0:
			continue
		if v.distance_to(Route.END - Route.CENTER) < 2.2:
			continue
		# Keep sheep, harvest wagon, haystack, rim trees & fences 100% clear of bushes/boulders/wildflowers!
		if v.distance_to(Vector2(3.6, -2.6)) < 2.2 or v.distance_to(Vector2(-6.5, -3.8)) < 1.95:
			continue
		var prop_blocked := false
		for s in sheep_specs:
			if v.distance_to(s["pos"]) < 1.55:
				prop_blocked = true
				break
		if not prop_blocked:
			for tspec in rim_trees:
				if v.distance_to(tspec[0]) < 1.50:
					prop_blocked = true
					break
		if not prop_blocked:
			for fl in fences:
				if v.distance_to(Geometry2D.get_closest_point_to_segment(v, fl[0], fl[1])) < 0.95:
					prop_blocked = true
					break
		if prop_blocked:
			continue
		var on_lane := false
		for j in range(1, Route.LANE.size()):
			if v.distance_to(Geometry2D.get_closest_point_to_segment(v, Route.LANE[j - 1], Route.LANE[j])) < 1.6:
				on_lane = true
				break
		if on_lane:
			continue
		var p := Route.surface(v)
		if bushes.size() < 14 and n_rng.randf() < 0.36:
			bushes.append({"pos": p - Vector3.UP * 0.06, "h": n_rng.randf_range(0.56, 0.92), "yaw": n_rng.randf_range(0.0, TAU)})
		elif boulders.size() < 10 and n_rng.randf() < 0.34:
			var bh := n_rng.randf_range(0.62, 1.08)
			var bpos := p - Vector3.UP * 0.14
			boulders.append({"pos": bpos, "h": bh, "yaw": n_rng.randf_range(0.0, TAU)})
			var bcol := CollisionShape3D.new()
			var bcyl := CylinderShape3D.new()
			bcyl.radius = 0.44 * bh
			bcyl.height = bh * 0.96
			bcol.shape = bcyl
			bcol.position = bpos + Vector3.UP * (bh * 0.44)
			body.add_child(bcol)
		elif flowers.size() < 26:
			flowers.append({"pos": p - Vector3.UP * 0.03, "h": n_rng.randf_range(0.26, 0.46), "yaw": n_rng.randf_range(0.0, TAU)})

	var grass_xforms: Array[Transform3D] = []
	for _i in range(2800):
		var v := Vector2(n_rng.randf_range(-9.8, 9.8), n_rng.randf_range(-7.8, 7.6))
		if (v / Route.RADII).length() > 0.89 or v.length() < 1.85 or v.distance_to(Route.BENCH) < 1.55:
			continue
		var on_lane := false
		for j in range(1, Route.LANE.size()):
			if v.distance_to(Geometry2D.get_closest_point_to_segment(v, Route.LANE[j - 1], Route.LANE[j])) < 0.95:
				on_lane = true
				break
		if on_lane:
			continue
		var p := Route.surface(v)
		var sc := n_rng.randf_range(0.62, 1.24)
		var b := Basis(Vector3.UP, n_rng.randf_range(0.0, TAU)).scaled(Vector3(sc, sc, sc))
		grass_xforms.append(Transform3D(b, p - Vector3.UP * 0.04))

	var TreeLib := preload("res://scripts/scenery/ghibli_tree_library.gd")
	TreeLib.build_tree_batch(island, "PasturePine", "pine", pines, 0.68, true, true, true)
	TreeLib.build_tree_batch(island, "PastureOak", "oak", oaks, 0.76, true, true, true)
	NatureBatchHelper.build_multimesh_batch(island, "PastureStyledBushes", "res://assets/models/nature/flowering_bush.glb", bushes, 0.28, 1, false, false)
	NatureBatchHelper.build_multimesh_batch(island, "PastureStyledBoulders", "res://assets/models/nature/mossy_boulder_cluster.glb", boulders, 0.0, 0, false, false)
	NatureBatchHelper.build_multimesh_batch(island, "PastureStyledWildflowers", "res://assets/models/nature/wildflower_patch.glb", flowers, 0.34, 1, false, false)
	NatureBatchHelper.build_grass_carpet(island, "PastureWindGrass", grass_xforms, Color(0.32, 0.66, 0.24), Color(0.76, 0.90, 0.36))

func _west_mooring_pier(island: Node3D, body: StaticBody3D) -> void:
	# Cozy weathered oak & pine sky-mooring pier inside the west fence gap (south of z=3.05,
	# keeping the z=2.45 west cliff test path completely unobstructed).
	var p_in := Vector2(-6.5, 3.35)
	var p_mid := Vector2(-7.25, 3.58)
	var p_tip := Vector2(-9.35, 4.22)
	var axis2 := p_mid.direction_to(p_tip)
	var side2 := axis2.orthogonal()
	var axis := Vector3(axis2.x, 0.0, axis2.y)
	var side := Vector3(side2.x, 0.0, side2.y)
	var frame := Basis(side, Vector3.UP, -axis)
	var deck_y := 0.14
	var width := 1.56

	var pier_body := StaticBody3D.new()
	pier_body.name = "WestMooringPierDeck"
	pier_body.collision_layer = 3
	island.add_child(pier_body)

	# Gentle timber entry ramp from meadow surface up to pier deck
	var in_surf := Route.surface(p_in)
	var r_a := Vector3(p_in.x, in_surf.y - 0.01, p_in.y)
	var r_b := Vector3(p_mid.x, deck_y, p_mid.y)
	var r_len := r_a.distance_to(r_b)
	var r_along := r_a.direction_to(r_b)
	var r_up := side.cross(r_along).normalized()
	var r_frame := Basis(side, r_up, -r_along)
	var r_mid := r_a.lerp(r_b, 0.5)
	Route.box(pier_body, r_mid - r_up * 0.10, Vector3(width, 0.20, r_len + 0.12), r_frame)
	for i in 3:
		var rp := r_a.lerp(r_b, (float(i) + 0.5) / 3.0)
		var rcol := PINE.lerp(OAK, 0.18 + 0.08 * float(i % 2))
		detail.box(rp - r_up * 0.05, Vector3(width, 0.10, r_len / 3.0 - 0.01), rcol, r_frame)

	# Main level boarding deck
	var d_a := Vector3(p_mid.x, deck_y, p_mid.y)
	var d_b := Vector3(p_tip.x, deck_y, p_tip.y)
	var d_len := d_a.distance_to(d_b)
	var d_mid := d_a.lerp(d_b, 0.5)
	Route.box(pier_body, d_mid - Vector3.UP * 0.105, Vector3(width, 0.21, d_len), frame)

	var planks := ceili(d_len / 0.28)
	for i in planks:
		var pl_pos := d_a.lerp(d_b, (float(i) + 0.5) / float(planks))
		var plank_col := Color("cfa070").lerp(Color("e8c28c"), 0.5 + 0.35 * sin(float(i) * 2.7))
		detail.box(pl_pos - Vector3.UP * 0.055, Vector3(width, 0.11, d_len / float(planks) - 0.012), plank_col, frame)
		for sx: float in [-0.60, 0.60]:
			detail.box(pl_pos + side * sx + Vector3.UP * 0.004, Vector3(0.036, 0.01, 0.036), Color("6e5045"), frame)

	# Under-deck joists & deep timber pilings anchored into the limestone cliff
	for sx: float in [-0.64, 0.64]:
		detail.box(d_mid + side * sx - Vector3.UP * 0.16, Vector3(0.14, 0.16, d_len + 0.08), OAK, frame)
	for t_pile in [0.18, 0.88]:
		var bp := d_a.lerp(d_b, t_pile)
		for sx: float in [-0.62, 0.62]:
			var pp := bp + side * sx
			detail.pole(pp - Vector3.UP * 2.25, pp - Vector3.UP * 0.06, 0.11, 0.095, OAK, 8)

	# Low side timber curbs & rope-wrapped mooring bollards at the pier tip
	for sx: float in [-0.71, 0.71]:
		detail.box(d_mid + side * sx + Vector3.UP * 0.04, Vector3(0.11, 0.09, d_len), Color("a8744f"), frame)
		var bollard := d_b - axis * 0.28 + side * (sx * 0.90)
		var b_glb := ModelStyleHelper.instantiate_styled_glb("res://assets/models/props/mooring_bollard_set.glb", 0.62, Color(0.54, 0.74, 0.88))
		if b_glb:
			b_glb.name = "WestPierBollard_%s" % ("L" if sx < 0.0 else "R")
			b_glb.position = bollard
			b_glb.rotation_degrees.y = 28.0 if sx < 0.0 else -148.0
			island.add_child(b_glb)
		else:
			detail.pole(bollard - Vector3.UP * 0.12, bollard + Vector3.UP * 0.58, 0.115, 0.098, OAK, 10)
			detail.pole(bollard + Vector3.UP * 0.58, bollard + Vector3.UP * 0.64, 0.132, 0.118, Color("77523f"), 10)
			for r_turn in range(3):
				var ry := 0.22 + float(r_turn) * 0.065
				detail.pole(bollard + Vector3.UP * ry, bollard + Vector3.UP * (ry + 0.05), 0.122, 0.122, Color("f0cf8c"), 10)
		var bcol := CollisionShape3D.new()
		var bcyl := CylinderShape3D.new()
		bcyl.radius = 0.14
		bcyl.height = 0.85
		bcol.shape = bcyl
		bcol.position = bollard + Vector3.UP * 0.36
		body.add_child(bcol)

	# Harbor lantern post at the south shoreward edge of the mooring pier
	var lamp_glb := ModelStyleHelper.instantiate_styled_glb("res://assets/models/props/harbor_lantern_post.glb", 2.30, Color(0.54, 0.74, 0.88))
	if lamp_glb:
		lamp_glb.name = "WestPierHarborLamp"
		lamp_glb.position = d_a + axis * 0.12 - side * 0.68
		lamp_glb.rotation_degrees.y = 18.0
		island.add_child(lamp_glb)

	# Cozy south-side mooring wind-pennant & brass post cap (clear of disembark zone)
	var post_base := d_a + axis * 0.45 - side * 0.68
	detail.pole(post_base - Vector3.UP * 0.15, post_base + Vector3.UP * 1.48, 0.075, 0.058, OAK, 8)
	detail.pole(post_base + Vector3.UP * 1.48, post_base + Vector3.UP * 1.60, 0.088, 0.045, Color("d4a44a"), 8)
	var tip := post_base + Vector3.UP * 1.42
	detail.quad(tip, tip + side * 0.54, tip + side * 0.44 - Vector3.UP * 0.26, tip - Vector3.UP * 0.26, Color("3187a7"))
	var pcol := CollisionShape3D.new()
	var pcyl := CylinderShape3D.new()
	pcyl.radius = 0.11
	pcyl.height = 1.6
	pcol.shape = pcyl
	pcol.position = post_base + Vector3.UP * 0.72
	body.add_child(pcol)
