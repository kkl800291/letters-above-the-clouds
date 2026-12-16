extends RefCounted
## Small, static pieces share a surface. Colors passed here are in artist (sRGB) space.
var surface := SurfaceTool.new()
var count := 0

func _init() -> void:
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_normal(Vector3.UP)

func triangle(a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
	surface.set_color(tint.srgb_to_linear())
	surface.add_vertex(a)
	surface.add_vertex(b)
	surface.add_vertex(c)
	count += 1

func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color) -> void:
	triangle(a, b, c, tint)
	triangle(a, c, d, tint)

func box(p: Vector3, size: Vector3, tint: Color, basis := Basis.IDENTITY) -> void:
	var x := basis.x * size.x * 0.5
	var y := basis.y * size.y * 0.5
	var z := basis.z * size.z * 0.5
	quad(p-y-x+z, p-y+x+z, p+y+x+z, p+y-x+z, tint)
	quad(p-y+x-z, p-y-x-z, p+y-x-z, p+y+x-z, tint.darkened(0.15))
	quad(p-y-x-z, p-y-x+z, p+y-x+z, p+y-x-z, tint.lightened(0.04))
	quad(p-y+x-z, p-y+x+z, p+y+x+z, p+y+x-z, tint*Color(0.76,0.82,0.91))
	quad(p+y-x-z, p+y+x-z, p+y+x+z, p+y-x+z, tint.lightened(0.15))
	quad(p-y-x-z, p-y+x-z, p-y+x+z, p-y-x+z, tint.darkened(0.23))

func pole(a: Vector3, b: Vector3, r0: float, r1: float, tint: Color, sides := 7) -> void:
	var axis := (b-a).normalized()
	var x := axis.cross(Vector3.RIGHT if absf(axis.x) < 0.9 else Vector3.FORWARD).normalized()
	var y := axis.cross(x)
	var n := x
	for i in range(sides):
		var theta := TAU * (i+1) / sides
		var next := x*cos(theta) + y*sin(theta)
		var sun := clampf((n+next).dot(Vector3(-0.54,0.69,0.46))*0.5, -1.0, 1.0)
		var col := tint * Color(0.89+0.22*sun,0.90+0.18*sun,0.96+0.08*sun)
		quad(a+n*r0, a+next*r0, b+next*r1, b+n*r1, col)
		triangle(b, b+next*r1, b+n*r1, tint.lightened(0.14))
		n = next

# A slightly folded, broad-tipped leaf, also used for flower petals.
func leaf(p: Vector3, tip: Vector3, side: Vector3, tint: Color) -> void:
	var d := tip-p
	var m := p + d*0.58
	var l := m-side
	var r := m+side
	triangle(p,l,r,tint)
	quad(l,tip-side*0.45,tip+side*0.45,r,tint.lightened(0.038))

func finish(parent: Node3D, title: String, material: Material, shadows := true) -> MeshInstance3D:
	if count == 0:
		return null
	var mi := MeshInstance3D.new()
	mi.name = title
	mi.mesh = surface.commit()
	mi.material_override = material
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi
