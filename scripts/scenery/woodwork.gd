extends RefCounted
const Batch := preload("res://scripts/scenery/paint_batch.gd")
const BEAM := Color("966548")
const OAK := Color("bc8760")
const TOP := Color("dfad7e")
const ROPE := Color("d8b687")
const IRON := Color("4b5759")

static func bridge(parent: Node3D, mat: Material, rise: float, slope: float) -> void:
	var b := Batch.new()
	for side in [-1.0,1.0]:
		var last := Vector3.ZERO
		for i in range(17):
			var t := i/16.0
			var p := Vector3(4.4*(t-0.5),sin(t*PI)*rise + slope*(t-0.5),side*0.96)
			if i%4 == 0:
				var r := 0.064 if i%8 else 0.094
				b.pole(p-Vector3.UP*0.15,p+Vector3.UP*0.70,r,r*0.9,BEAM,8)
				b.pole(p+Vector3.UP*0.60,p+Vector3.UP*0.68,r*1.17,r*1.17,IRON)
				b.pole(p+Vector3.UP*0.68,p+Vector3.UP*0.755,r*1.27,r*1.06,TOP)
			elif i%2==0:
				b.pole(p,p+Vector3.UP*0.58,0.041,0.036,OAK,5)
			if i>0:
				var span := p-last
				var mid := p.lerp(last,0.5)
				var rot := Basis(Vector3.BACK,atan2(span.y,span.x))
				b.box(mid+Vector3.UP*0.592,Vector3(span.length()+0.015,0.093,0.115),TOP,rot)
				b.box(mid-Vector3.UP*0.038,Vector3(span.length()+0.018,0.23,0.136),BEAM,rot)
				b.box(mid+Vector3.UP*0.077,Vector3(span.length()+0.010,0.044,0.15),OAK,rot)
			last = p
	b.finish(parent,"SteamBentRails",mat)

static func jetty(parent: Node3D, mat: Material) -> void:
	var b := Batch.new()
	for side in [-1.0,1.0]:
		var z: float = side*1.15
		b.box(Vector3(0.14,-0.166,z),Vector3(4.94,0.21,0.21),BEAM)
		for x in [-1.9,-0.1,1.6]:
			var p := Vector3(x,0,z)
			b.pole(p-Vector3.UP*2.20,p+Vector3.UP*0.48,0.116,0.122,BEAM,9)
			b.pole(p+Vector3.UP*0.46,p+Vector3.UP*0.52,0.147,0.134,TOP,9)
			b.pole(p+Vector3.UP*0.27,p+Vector3.UP*0.39,0.137,0.137,IRON,9)
			for band in range(3):
				var start := p+Vector3.UP*(0.26+band*0.036)
				b.pole(start,start+Vector3.UP*0.028,0.142,0.142,ROPE,10)
			if x<1.0:
				b.pole(p-Vector3.UP*1.44,p+Vector3(1.67,-0.25,0),0.102,0.109,OAK,6)
				b.pole(p-Vector3.UP*0.36,p+Vector3(1.65,-1.22,0),0.067,0.075,BEAM,6)
				var prev := p+Vector3.UP*0.34
				for i in range(1,9):
					var t := i/8.0
					var next := p+Vector3((1.80 if x < -1.0 else 1.70)*t,0.34-0.17*sin(PI*t),0.0)
					b.pole(prev,next,0.025,0.025,ROPE,5)
					prev = next
	var pole := Vector3(1.62,0.35,-1.15)
	b.pole(pole,pole+Vector3.UP*1.65,0.048,0.037,BEAM)
	b.pole(pole+Vector3.UP*1.64,pole+Vector3.UP*1.74,0.076,0.06,TOP)
	var flag := pole + Vector3.UP*1.56
	b.triangle(flag,flag+Vector3(0.72,-0.10,0.08),flag-Vector3.UP*0.43,Color("de5440"))
	b.triangle(flag+Vector3(0,-0.06,0.01),flag+Vector3(0.48,-0.13,0.08),flag-Vector3.UP*0.34+Vector3.BACK*0.01,Color("fff4ce"))
	b.finish(parent,"JettyJoinery",mat)

static func garden(land: Node3D, mat: Material) -> void:
	var b := Batch.new()
	for line in [[Vector2(10.36,-5.7),Vector2(13.83,-4.88)],
			[Vector2(14.67,-4.73),Vector2(16.24,-4.96)],
			[Vector2(5.21,-6.48),Vector2(7.68,-6.34)],
			[Vector2(14.05,-10.61),Vector2(16.71,-10.75)]]:
		var count := ceili(line[0].distance_to(line[1])/1.12)
		var prev := Vector3.ZERO
		for i in range(count+1):
			var xy: Vector2 = line[0].lerp(line[1],float(i)/count)
			var p := Vector3(xy.x,land.get_surface_height(xy.x,xy.y),xy.y)
			b.pole(p-Vector3.UP*0.05,p+Vector3.UP*0.71,0.069,0.067,BEAM,6)
			b.pole(p+Vector3.UP*0.65,p+Vector3.UP*0.72,0.077,0.077,TOP,6)
			if i>0:
				for h in [0.24,0.50]:
					var offset := Vector3(0,h,0.046)
					b.pole(prev+offset,p+offset,0.043,0.046,OAK,5)
			prev = p
	b.finish(land,"OrchardFences",mat)

static func lookout(land: Node3D, mat: Material) -> void:
	var perch := StaticBody3D.new()
	perch.name = "EastLookout"
	perch.position = Vector3(15.28,land.get_surface_height(15.28,4.53),4.53)
	perch.rotation.y = -0.32
	land.add_child(perch)
	var bench_glb := ModelStyleHelper.instantiate_styled_glb("res://assets/models/props/scenic_bench.glb", 1.10, Color(0.52, 0.72, 0.86))
	if bench_glb:
		bench_glb.name = "Bench"
		bench_glb.rotation_degrees.y = -90.0
		bench_glb.scale = Vector3(1.22, 1.0, 1.0)
		perch.add_child(bench_glb)
	else:
		var b := Batch.new()
		for side in [-0.79,0.79]:
			for depth in [-0.20,0.20]:
				b.box(Vector3(side,0.15,depth),Vector3(0.116,0.69,0.105),BEAM)
			b.box(Vector3(side,0.59,-0.24),Vector3(0.09,0.91,0.09),BEAM)
			b.box(Vector3(side,0.403,0),Vector3(0.13,0.089,0.65),BEAM)
		for i in range(3):
			b.box(Vector3(0,0.48,0.20-i*0.20),Vector3(2.06,0.064,0.173),TOP)
		for i in range(2):
			b.box(Vector3(0,0.78+i*0.191,-0.214),Vector3(2.06,0.17,0.069),OAK)
		b.finish(perch,"Bench",mat)
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.02,0.50,0.55)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = 0.25
	perch.add_child(collider)
