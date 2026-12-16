extends RefCounted
const Batch := preload("res://scripts/scenery/paint_batch.gd")
const Route := preload("res://scripts/scenery/windmill_island/route.gd")
const Bridge := preload("res://scripts/scenery/windmill_island/bridge.gd")
const Pasture := preload("res://scripts/scenery/windmill_island/pasture.gd")

func build(land: Node3D, paint: Material) -> Node3D:
	var island := Node3D.new()
	island.name = "DistantWindmillIsland"
	island.position = Vector3(Route.CENTER.x, Route.BASE, Route.CENTER.y)
	land.add_child(island)
	Bridge.build(land,paint)
	Pasture.new().build(island,paint)
	var hub := Route.surface(Vector2.ZERO)
	var tower := StaticBody3D.new()
	tower.name = "Tower"
	tower.position = hub
	island.add_child(tower)
	var col := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = 1.17
	cylinder.height = 6.2
	col.shape = cylinder
	col.position.y = 2.95
	tower.add_child(col)
	# Solid masonry plinth skirt seated into the hill slope so no edge hovers on -X downhill side.
	var plinth := Batch.new()
	plinth.pole(Vector3.DOWN * 0.42, Vector3.UP * 0.06, 1.17, 1.13, Color("b4a38c"), 16)
	plinth.finish(tower, "TowerStonePlinth", paint)
	var tower_glb := ModelStyleHelper.instantiate_styled_glb("res://assets/models/buildings/windmill_tower.glb", 6.35, Color(0.54, 0.74, 0.88))
	if tower_glb:
		tower_glb.position.y = -0.22
		tower_glb.rotation_degrees.y = -90.0 # Face the blue arched door toward +Z path & keeper
		tower_glb.scale = Vector3(0.50, 0.95, 0.50)
		tower.add_child(tower_glb)
	else:
		var mill := Batch.new()
		var top := Vector3.UP*5.45
		mill.pole(Vector3.DOWN*0.18,top,1.13,0.705,Color("fff9e7"),16)
		mill.pole(Vector3.DOWN*0.18,Vector3.UP*0.25,1.17,1.12,Color("bba68e"),16)
		mill.pole(top-Vector3.UP*0.12,top+Vector3.UP*0.08,0.87,0.93,Color("626882"),16)
		mill.pole(top+Vector3.UP*0.08,top+Vector3.UP*1.15,0.94,0.045,Color("b95338"),16)
		mill.box(Vector3(0,0.84,1.09),Vector3(0.83,1.74,0.14),Color("486882"))
		for j in range(2):
			mill.box(Vector3(0,2.35+j*0.94,0.95-j*0.072),Vector3(0.24,0.41,0.075),Color("466687"))
		mill.pole(Vector3(0.26,0.78,1.14),Vector3(0.26,0.78,1.23),0.05,0.05,Color("ffcf69"))
		mill.pole(Vector3(0,4.89,0),Vector3(0,4.89,1.12),0.19,0.19,Color("805237"),10)
		mill.finish(tower,"LimewashedTower",paint)
	var rotor := Node3D.new()
	# Place rotor hub strictly outside the slender tower wall & roof cornice
	# so the spinning 2.68m sails clear every tower vertex & head height across 360 deg.
	rotor.position = hub + Vector3(0.0, 4.78, 1.62)
	rotor.rotation.z = 0.89
	island.add_child(rotor)
	var sails := Batch.new()
	for i in range(4):
		var basis := Basis(Vector3.BACK, PI * 0.5 * i)
		sails.box(basis * Vector3(0.0, 1.34, 0.0), Vector3(0.082, 2.68, 0.10), Color("856753"), basis)
		sails.quad(basis * Vector3(0.0, 0.58, 0.0), basis * Vector3(0.32, 0.66, 0.0), basis * Vector3(0.52, 2.64, 0.0), basis * Vector3(0.0, 2.66, 0.0), Color("fffef0"))
		for j in range(4):
			sails.box(basis * Vector3(0.19, 0.92 + j * 0.50, 0.036), Vector3(0.40, 0.032, 0.038), Color("c4b49e"), basis)
	# Heavy timber driveshaft extending cleanly back into the windmill cupola (Z = 1.62 -> 0.46)
	sails.pole(Vector3(0.0, 0.0, 0.06), Vector3(0.0, 0.0, -1.16), 0.21, 0.17, Color("854937"), 12)
	sails.pole(Vector3(0.0, 0.0, 0.06), Vector3(0.0, 0.0, 0.18), 0.23, 0.11, Color("6c392b"), 12)
	sails.finish(rotor, "LinenSails", paint, false)
	return rotor
