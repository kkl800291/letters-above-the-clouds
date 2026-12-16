extends RefCounted
const Route := preload("res://scripts/scenery/windmill_island/route.gd")
const Batch := preload("res://scripts/scenery/paint_batch.gd")
const OAK := Color("916049")
const ROPE := Color("f7d99c")
const BLUE := Color("3187a7")

static func build(land: Node3D, paint: Material) -> void:
	var b := Batch.new()
	var start := Vector3(Route.START.x, Route.ENTRY_Y, Route.START.y)
	var end := Vector3(Route.END.x, Route.BASE+0.012, Route.END.y)
	var axis := (end-start).slide(Vector3.UP).normalized()
	var side := axis.cross(Vector3.UP)
	# Level out before crossing the pasture rim. No vertical lip on either bank.
	var landing := end-axis*2.85
	for pair in [[start,landing],[landing,end]]:
		var a: Vector3 = pair[0]
		var z: Vector3 = pair[1]
		var length := a.distance_to(z)
		var along := a.direction_to(z)
		var up := side.cross(along)
		var frame := Basis(side, up, -along)
		var mid := a.lerp(z,0.5)
		var deck := StaticBody3D.new()
		deck.name = "FarwindDeck"
		deck.collision_layer = 3
		land.add_child(deck,true)
		Route.box(deck, mid-up*0.105, Vector3(2.56,0.21,length+0.08), frame)
		var boards := ceili(length/0.32)
		for i in boards:
			var p := a.lerp(z,(i+0.5)/boards)
			var col := Color("cb9260").lerp(Color("f2c893"),0.5+0.46*sin(i*4.9))
			b.box(p-up*0.066,Vector3(2.56,0.132,length/boards-0.008),col,frame)
			for sign_x: float in [-1.0,1.0]:
				var nail := p+side*sign_x*0.98
				b.box(nail,Vector3(0.04,0.009,0.04),Color("775349"),frame)
		var rails := StaticBody3D.new()
		land.add_child(rails)
		var spans := roundi(length/1.56)
		for x: float in [-1.18,1.18]:
			var offset := side*x
			Route.box(rails,mid+offset+up*0.58,Vector3(0.15,1.32,length+0.10),frame)
			b.box(mid+offset-up*0.17,Vector3(0.20,0.21,length),OAK,frame)
			for i in spans+1:
				var p := a.lerp(z,float(i)/spans)+offset
				if i < spans or z == end:
					b.box(p+Vector3.UP*0.38,Vector3(0.14,1.43,0.14),OAK,frame)
					b.pole(p+Vector3.UP*0.91,p+Vector3.UP*1.01,0.112,0.112,ROPE)
				if i == spans:
					break
				var q := p+along*length/spans
				for h: float in [0.46,0.96]:
					var m := p.lerp(q,0.5)+Vector3.UP*(h-0.07)
					b.pole(p+Vector3.UP*h,m,0.036,0.036,ROPE,5)
					b.pole(m,q+Vector3.UP*h,0.036,0.036,ROPE,5)
					if h > 0.9 and i%2 == 0:
						b.triangle(m-along*0.14,m+along*0.14,m-Vector3.UP*0.29,BLUE if i%4 else Color("e26645"))
	# Beveled oak approach threshold aprons at both banks so the bridge deck joins terrain seamlessly
	var flat_frame := Basis(side, Vector3.UP, -axis)
	b.box(start - Vector3.UP * 0.065 - axis * 0.08, Vector3(2.58, 0.14, 0.24), OAK, flat_frame)
	b.box(end - Vector3.UP * 0.065 + axis * 0.08, Vector3(2.58, 0.14, 0.24), OAK, flat_frame)
	var pole_body := StaticBody3D.new()
	pole_body.name = "FarwindPennantColliders"
	pole_body.collision_layer = 1
	pole_body.collision_mask = 0
	land.add_child(pole_body)
	for v in [Vector2(-8.12,-0.78), Vector2(-8.84,-5.8), Vector2(-18.28,-20.58)]:
		var y: float = land.get_surface_height(v.x,v.y) if v.x > -10 else (Route.BASE + Route.surface(v - Route.CENTER).y)
		var p := Vector3(v.x,y,v.y)
		b.pole(p-Vector3.UP*0.14,p+Vector3.UP*1.73,0.064,0.048,OAK)
		var pcol := CollisionShape3D.new()
		var pcyl := CylinderShape3D.new()
		pcyl.radius = 0.10
		pcyl.height = 1.80
		pcol.shape = pcyl
		pcol.position = p + Vector3.UP * 0.85
		pole_body.add_child(pcol)
		var tip := p+Vector3.UP*1.62
		b.quad(tip,tip+Vector3.RIGHT*0.69,tip+Vector3(0.56,-0.32,0),tip-Vector3.UP*0.32,BLUE)
		for i in 4:
			var spoke := Vector3(cos(i*PI/2),sin(i*PI/2),0)
			var hub := tip+Vector3(0.28,-0.16,0.01)
			b.triangle(hub,hub+spoke*0.13,hub+spoke*0.12+spoke.cross(Vector3.BACK)*0.065,Color.WHITE)
	b.finish(land,"FarwindFootbridge",paint)
