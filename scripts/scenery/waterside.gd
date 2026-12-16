extends RefCounted
## Place groups along the carved channel; never scatter flowers onto the footpath.
const Batch := preload("res://scripts/scenery/paint_batch.gd")
const PETALS := [Color("fffdf5"), Color("8ad8ff"), Color("fff1ad")]
var rng := RandomNumberGenerator.new()
var flora := Batch.new()
var stones := Batch.new()
var land: Node3D

func build(island: Node3D, stone_mat: Material, herb_mat: Material) -> void:
	land = island
	rng.seed = 47096
	for i in range(57):
		var z := rng.randf_range(-13.75,6.15)
		if absf(z-0.25)<1.55:
			continue
		var side := -1.0 if i%2 == 0 else 1.0
		var x: float = land._stream_center_x(z)+side*land._stream_width(z)*rng.randf_range(0.73,1.18)
		var anchor := Vector2(x,z)
		if land._island_sdf(x,z) > -0.03:
			continue
		if i%3 != 1:
			_stones_at(anchor, rng.randf_range(0.16,0.49))
		for j in range(3):
			var v := anchor + _scatter(0.36)
			_lilies(_at(v),rng.randf_range(0.20,0.49))
	for xy in [Vector2(-7.92,-1.47),Vector2(-6.1,2.71),Vector2(-8.81,4.35),
			Vector2(-3.89,5.35),Vector2(-4.63,-5.6),Vector2(2.68,-5.97),Vector2(11.1,6.74),
			Vector2(8.9,-6.78),Vector2(6.31,-0.53),Vector2(-4.16,10.14)]:
		_stones_at(xy,rng.randf_range(0.40,0.68))
		_lilies(_at(xy + Vector2(-0.35,0.26)),0.52)
		_cluster(xy+Vector2(0.52,0.37), 1,10)
	# Meadow flowers follow patches of different species, leaving open sweeps of grass.
	for i in range(72):
		var v := Vector2(rng.randf_range(-11.0,17.5),rng.randf_range(-12.5,12.1))
		if not _grows_here(v):
			continue
		var family := 0 if i%3 == 0 else (1 if i%3 == 1 else 2)
		_cluster(v,family,rng.randi_range(4,10))
	for xy in [Vector2(-8.41,2.22), Vector2(-2.2,6.94), Vector2(0.91,8.01), Vector2(5.86,0.60),
			Vector2(10.83,1.31),Vector2(8.09,0.28),Vector2(1.55,-3.83),Vector2(-6.34,-2.0),
			Vector2(10.2,-8.73),Vector2(13.3,-8.05),Vector2(0.7,3.58),Vector2(-4.56,4.1)]:
		_cluster(xy,0,10)
		_cluster(xy+Vector2(0.48,0.26),1,6)
	# Fine gravel at the shoulders of the paths, with the middle worn smooth.
	for i in range(980):
		var p := Vector2(rng.randf_range(-11.9,15.2),rng.randf_range(-9.85,5.8))
		if land._path_weight(p.x,p.y) < 0.56 or land._stream_depth(p.x,p.y)>0.05:
			continue
		var sc := rng.randf_range(0.028,0.10)
		var ground := _at(p)+Vector3.UP*0.012
		_rock(ground,Vector3(sc,0.014,sc*0.72),Color("dec19a").lerp(Color("fff2cf"),rng.randf()),5)
	_cliff()
	stones.finish(land, "RiverStonesAndCliffs",stone_mat)
	flora.finish(land, "CreekFlowersAndIrises",herb_mat,false)

func _at(p: Vector2) -> Vector3:
	return Vector3(p.x,land.get_surface_height(p.x,p.y),p.y)

func _scatter(radius: float) -> Vector2:
	return Vector2.from_angle(rng.randf()*TAU)*sqrt(rng.randf())*radius

func _grows_here(p: Vector2) -> bool:
	return land._island_sdf(p.x,p.y) < -0.03 and land._path_weight(p.x,p.y)<0.43 and land._stream_depth(p.x,p.y)<0.14

func _cluster(p: Vector2, family: int, count: int) -> void:
	for i in range(count):
		var xy := p+_scatter(0.66)*Vector2(1.16,0.64)
		if not _grows_here(xy):
			continue
		var base := _at(xy)
		var size := rng.randf_range(0.66,1.24)
		var height := rng.randf_range(0.20,0.37) * size
		var head := base + Vector3(rng.randf_range(-0.06,0.10),height,0)
		var sun := Color("e5aa39")
		var tint: Color = PETALS[family]
		if family == 1:
			tint = tint.lerp(Color("579bf9"),rng.randf()*0.83)
			sun = Color("fff9dd")
		var radius := (0.095 if family == 0 else 0.083)*size
		var axis := Vector3(0.0, rng.randf_range(0.38,0.84), -0.7).normalized()
		var lean := Vector3(0.0,0.004,0.006)
		flora.triangle(base-Vector3.RIGHT*0.012,head,base+Vector3.RIGHT*0.012,Color("438449"))
		for j in range(5):
			var a := TAU*j/5.0+i
			var d := Vector3.RIGHT*cos(a)+axis*sin(a)
			var w := -Vector3.RIGHT*sin(a)+axis*cos(a)
			flora.leaf(head,head+d*radius,w*(radius*0.39),tint)
		flora.quad(head+lean-axis*radius*0.29,head+lean+Vector3.RIGHT*radius*0.31,
			head+lean+axis*radius*0.29,head+lean-Vector3.RIGHT*radius*0.31,sun)
		if i%3==0:
			_lilies(base,height*0.74)

func _lilies(p: Vector3, h: float) -> void:
	for i in range(10):
		var a := i*2.4+rng.randf()*0.46
		var dir := Vector3(cos(a),0,sin(a))
		var width := Vector3(-dir.z,0,dir.x)*h*rng.randf_range(0.08,0.15)
		var tint := Color("237261").lerp(Color("afcf42"),rng.randf())
		var tip := p + dir*h*rng.randf_range(0.37,0.9) + Vector3.UP*h*rng.randf_range(0.42,1.18)
		var joint := p.lerp(tip,0.45) + Vector3.UP*h*0.21
		flora.triangle(p,joint-width,joint+width,tint)
		flora.triangle(joint+width,joint-width,tip,tint.lightened(0.10))

func _stones_at(pos: Vector2, size: float) -> void:
	var color := Color("939eaa").lerp(Color("d6d1bb"),rng.randf())
	for i in range(4):
		var v := pos if i==0 else pos+_scatter(size*1.54)
		if land._path_weight(v.x,v.y)>0.55: continue
		var r := size if i==0 else size*rng.randf_range(0.19,0.47)
		_rock(_at(v)-Vector3.UP*r*0.05,Vector3(r*1.24,r*rng.randf_range(0.52,0.92),r*0.92),color,8)

func _rock(p: Vector3, scale: Vector3, tint: Color, sides: int) -> void:
	var phase := rng.randf()*TAU
	var tip := p+Vector3(0.08,0.96,0.04)*scale
	var low := PackedVector3Array()
	var high := PackedVector3Array()
	for i in range(sides):
		var a := phase+TAU*i/sides
		var d := Vector3(cos(a),0,sin(a))*rng.randf_range(0.82,1.10)
		low.append(p+(d-Vector3.UP*0.37)*scale)
		high.append(p+(d*rng.randf_range(0.54,0.88)+Vector3.UP*rng.randf_range(0.40,0.85))*scale)
	for i in range(sides):
		var j := (i+1)%sides
		var slope := 0.5+cos(phase+TAU*(i+0.5)/sides+0.46)*0.5
		var side := tint.lerp(Color("577290"),slope*0.63+0.13)
		stones.quad(low[i],low[j],high[j],high[i],side)
		stones.triangle(high[i],high[j],tip,tint.lightened(rng.randf_range(0.04,0.24)))

func _cliff() -> void:
	for i in range(43):
		var z := -5.7+0.406*i
		if absf(z-6.52)<0.99: continue
		var x := -13.5
		while x < 0 and land._island_sdf(x,z)>-0.003:
			x += 0.08
		var top := _at(Vector2(x,z))
		var h := rng.randf_range(3.6,6.6)
		var tint := Color("c2cacf").lerp(Color("fff3d6"),rng.randf())
		_rock(top-Vector3.UP*(h+0.06),Vector3(rng.randf_range(0.58,1.24),h,0.98),tint,7)
		for j in range(4):
			var p := top+Vector3(-0.11,rng.randf_range(-0.24,0.03),rng.randf_range(-0.34,0.34))
			_lilies(p,rng.randf_range(0.14,0.30))
	_front_ledge()

func _front_ledge() -> void:
	# Sample the same implicit rim as the terrain, including the curve around the east meadow.
	var prev := Vector3.ZERO
	var prev_base := Vector3.ZERO
	var prev_lip := Vector3.ZERO
	var prev_toe := Vector3.ZERO
	for i in range(112):
		var dir := Vector2.from_angle(lerpf(-0.37,2.38,i/111.0))
		var radial := 6.0
		while radial < 25.0:
			var test := Vector2(3,-1.5)+dir*radial
			if land._island_sdf(test.x,test.y)>-0.018: break
			radial += 0.11
		var pt := Vector2(3,-1.5)+dir*radial
		var edge := _at(pt)
		var outward := Vector3(dir.x,0,dir.y)
		var lip := edge+outward*rng.randf_range(0.22,0.61)-Vector3.UP*rng.randf_range(0.08,0.32)
		var base := lip+outward*rng.randf_range(0.35,0.88)-Vector3.UP*rng.randf_range(0.39,1.0)
		var toe := base+outward*rng.randf_range(1.5,2.36)-Vector3.UP*rng.randf_range(5.9,8.5)
		if i>0:
			var green := Color("80b34f").lerp(Color("acd956"),rng.randf())
			var grey := Color("9faec2").lerp(Color("eee4d3"),rng.randf())
			stones.quad(prev,edge,lip,prev_lip,green)
			stones.quad(prev_lip,lip,base,prev_base,grey.lightened(0.08))
			stones.triangle(prev_base,base,toe,grey)
			stones.triangle(prev_base,toe,prev_toe,grey.lerp(Color("6b91ad"),0.31))
			for j in range(5):
				var v := lip.lerp(prev_lip,j/5.0)
				var drop := rng.randf_range(0.15,0.55)
				flora.leaf(v,v+outward*0.35-Vector3.UP*drop,Vector3(-dir.y,0,dir.x)*0.145,green)
			if i%5 == 0:
				var tuft := _at(pt-dir*0.37)
				_lilies(tuft,0.33)
				_stones_at(pt-dir*0.91,rng.randf_range(0.20,0.42))
		prev = edge
		prev_lip = lip
		prev_base = base
		prev_toe = toe
