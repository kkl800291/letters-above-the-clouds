extends RefCounted
## XZ coordinates in the valley. Pasture decoration uses local XZ instead.
const CENTER := Vector2(-20.9, -26.6)
const RADII := Vector2(10.5, 8.6)
const BASE := 2.29
const FORK := Vector2(-7.08, 0.16)
const TURN := Vector2(-7.12, -5.32)
const START := Vector2(-8.55, -7.6)
const END := Vector2(-17.0, -21.0)
const ENTRY_Y := 1.40
const HALF_WIDTH := 1.28
const BENCH := Vector2(-5.6, 4.2)
const DOOR := Vector2(0, 1.5)
const LANE := [END-CENTER, Vector2(2.0, 3.0), DOOR, Vector2(-2.5, 2.45), BENCH+Vector2(0,0.85)]

static func rim(angle: float) -> float:
	return 1.0 + 0.035*sin(angle*5.0) + 0.024*cos(angle*9.0)

static func contains(pos: Vector3) -> bool:
	var v := (Vector2(pos.x, pos.z)-CENTER)/RADII
	return pos.y > BASE-1.0 and v.length() <= rim(v.angle())

static func surface(v: Vector2) -> Vector3:
	var rise := 1.0-smoothstep(1.4, 6.5, v.length())
	var y := rise*(0.68 + 0.14*sin(v.x*0.72)*cos(v.y*0.52))
	return Vector3(v.x, y, v.y)

static func approach(p: Vector2) -> float:
	return minf(p.distance_to(Geometry2D.get_closest_point_to_segment(p, FORK, TURN)),
		p.distance_to(Geometry2D.get_closest_point_to_segment(p, TURN, START)))

static func bank(p: Vector2, y: float) -> float:
	var axis := (END-START).normalized()
	var d := (p-START).dot(axis)
	var lateral := absf((p-START).cross(axis))
	var weight := smoothstep(-1.8,-0.18,d)*(1.0-smoothstep(2.8,4.2,d))
	weight *= 1.0-smoothstep(HALF_WIDTH, HALF_WIDTH+0.65, lateral)
	var deck := lerpf(ENTRY_Y, BASE, d/START.distance_to(END))
	return lerpf(y, deck-0.015-maxf(d,0.0)*0.08, weight)

static func box(body: StaticBody3D, p: Vector3, size: Vector3, basis := Basis.IDENTITY) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	col.transform = Transform3D(basis,p)
	body.add_child(col)
