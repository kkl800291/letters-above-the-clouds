extends RefCounted

## Studio procedural mesh builder with true outward normals, UVs, chamfered bevels,
## lathed profiles, arched frames, and per-vertex contact AO in COLOR.a.

var _st := SurfaceTool.new()
var _tri_count := 0

func _init() -> void:
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)

func _lin(tint: Color, ao: float) -> Color:
	var c := tint.srgb_to_linear()
	c.a = clampf(ao, 0.25, 1.0)
	return c

func _emit(p: Vector3, n: Vector3, uv: Vector2, col: Color) -> void:
	_st.set_normal(n)
	_st.set_uv(uv)
	_st.set_color(col)
	_st.add_vertex(p)

## Emits one triangle guaranteed to wind clockwise (Godot front-face) toward `out_normal`.
func tri_oriented(
	a: Vector3, b: Vector3, c: Vector3,
	out_normal: Vector3,
	ua: Vector2, ub: Vector2, uc: Vector2,
	ca: Color, cb: Color, cc: Color
) -> void:
	var n := out_normal.normalized()
	if (c - a).cross(b - a).dot(n) < 0.0:
		_emit(a, n, ua, ca)
		_emit(c, n, uc, cc)
		_emit(b, n, ub, cb)
	else:
		_emit(a, n, ua, ca)
		_emit(b, n, ub, cb)
		_emit(c, n, uc, cc)
	_tri_count += 1

## Emits one triangle with per-vertex smooth normals, guaranteed clockwise toward `face_normal`.
func tri_smooth(
	a: Vector3, b: Vector3, c: Vector3,
	na: Vector3, nb: Vector3, nc: Vector3,
	face_normal: Vector3,
	ua: Vector2, ub: Vector2, uc: Vector2,
	ca: Color, cb: Color, cc: Color
) -> void:
	if (c - a).cross(b - a).dot(face_normal) < 0.0:
		_emit(a, na.normalized(), ua, ca)
		_emit(c, nc.normalized(), uc, cc)
		_emit(b, nb.normalized(), ub, cb)
	else:
		_emit(a, na.normalized(), ua, ca)
		_emit(b, nb.normalized(), ub, cb)
		_emit(c, nc.normalized(), uc, cc)
	_tri_count += 1

## Emits a flat-normal oriented quad with per-corner UVs and linear colors (alpha = AO).
func quad_oriented(
	a: Vector3, b: Vector3, c: Vector3, d: Vector3,
	out_normal: Vector3,
	ua: Vector2, ub: Vector2, uc: Vector2, ud: Vector2,
	ca: Color, cb: Color, cc: Color, cd: Color
) -> void:
	tri_oriented(a, b, c, out_normal, ua, ub, uc, ca, cb, cc)
	tri_oriented(a, c, d, out_normal, ua, uc, ud, ca, cc, cd)

## Simple oriented quad with uniform color and top/bottom AO gradient.
func quad(
	a: Vector3, b: Vector3, c: Vector3, d: Vector3,
	out_normal: Vector3,
	tint: Color,
	ao_ab: float = 1.0,
	ao_cd: float = 1.0
) -> void:
	var c_ab := _lin(tint, ao_ab)
	var c_cd := _lin(tint, ao_cd)
	quad_oriented(
		a, b, c, d, out_normal,
		Vector2(0.0, 1.0), Vector2(1.0, 1.0), Vector2(1.0, 0.0), Vector2(0.0, 0.0),
		c_ab, c_ab, c_cd, c_cd
	)

## Axis-aligned or oriented box with optional top/bottom AO gradient.
func box(
	center: Vector3,
	size: Vector3,
	tint: Color,
	ao_bottom: float = 0.86,
	ao_top: float = 1.0,
	basis: Basis = Basis.IDENTITY
) -> void:
	var hx := basis.x * (size.x * 0.5)
	var hy := basis.y * (size.y * 0.5)
	var hz := basis.z * (size.z * 0.5)
	var nx := basis.x.normalized()
	var ny := basis.y.normalized()
	var nz := basis.z.normalized()

	var p000 := center - hx - hy - hz
	var p100 := center + hx - hy - hz
	var p110 := center + hx + hy - hz
	var p010 := center - hx + hy - hz
	var p001 := center - hx - hy + hz
	var p101 := center + hx - hy + hz
	var p111 := center + hx + hy + hz
	var p011 := center - hx + hy + hz

	var cb := _lin(tint, ao_bottom)
	var ct := _lin(tint, ao_top)
	var c_top := _lin(tint.lightened(0.04), ao_top)
	var c_bot := _lin(tint.darkened(0.10), ao_bottom * 0.82)

	var u0 := Vector2(0.0, 1.0)
	var u1 := Vector2(1.0, 1.0)
	var u2 := Vector2(1.0, 0.0)
	var u3 := Vector2(0.0, 0.0)

	# +Z, -Z, +X, -X, +Y, -Y
	quad_oriented(p001, p101, p111, p011, nz, u0, u1, u2, u3, cb, cb, ct, ct)
	quad_oriented(p100, p000, p010, p110, -nz, u0, u1, u2, u3, cb, cb, ct, ct)
	quad_oriented(p101, p100, p110, p111, nx, u0, u1, u2, u3, cb, cb, ct, ct)
	quad_oriented(p000, p001, p011, p010, -nx, u0, u1, u2, u3, cb, cb, ct, ct)
	quad_oriented(p011, p111, p110, p010, ny, u0, u1, u2, u3, c_top, c_top, c_top, c_top)
	quad_oriented(p000, p100, p101, p001, -ny, u0, u1, u2, u3, c_bot, c_bot, c_bot, c_bot)

## Chamfered/beveled box with real 45-deg edge facets that catch warm morning rim light.
func bevel_box(
	center: Vector3,
	size: Vector3,
	bevel: float,
	tint: Color,
	ao_bottom: float = 0.86,
	ao_top: float = 1.0,
	basis: Basis = Basis.IDENTITY
) -> void:
	var b := minf(bevel, minf(size.x, minf(size.y, size.z)) * 0.32)
	if b <= 0.0005:
		box(center, size, tint, ao_bottom, ao_top, basis)
		return

	var hx := size.x * 0.5
	var hy := size.y * 0.5
	var hz := size.z * 0.5
	var ix := hx - b
	var iy := hy - b
	var iz := hz - b

	# Build a 3-slab chamfered prism (bottom inset -> mid full -> top inset) with crisp normals.
	var layers := [
		[-hy, ix, iz, ao_bottom * 0.85, tint.darkened(0.08)],
		[-iy, hx, hz, ao_bottom, tint],
		[iy, hx, hz, ao_top, tint.lightened(0.02)],
		[hy, ix, iz, ao_top, tint.lightened(0.05)],
	]

	var ring_pts: Array = []
	for layer in layers:
		var ly: float = layer[0]
		var lx: float = layer[1]
		var lz: float = layer[2]
		# 8-vertex chamfered octagon around Y (clockwise looking down +Y -> outward normals!)
		var bx := maxf(lx - b * 0.85, 0.0) if absf(ly) < hy - 0.0001 else lx
		var bz := maxf(lz - b * 0.85, 0.0) if absf(ly) < hy - 0.0001 else lz
		var pts: Array = [
			center + basis * Vector3(-bx, ly, lz),
			center + basis * Vector3(bx, ly, lz),
			center + basis * Vector3(lx, ly, bz),
			center + basis * Vector3(lx, ly, -bz),
			center + basis * Vector3(bx, ly, -lz),
			center + basis * Vector3(-bx, ly, -lz),
			center + basis * Vector3(-lx, ly, -bz),
			center + basis * Vector3(-lx, ly, bz),
		]
		ring_pts.append(pts)

	# Side & chamfer bands between consecutive rings
	for r in range(3):
		var r0: Array = ring_pts[r]
		var r1: Array = ring_pts[r + 1]
		var c0 := _lin(layers[r][4], layers[r][3])
		var c1 := _lin(layers[r + 1][4], layers[r + 1][3])
		for i in range(8):
			var j := (i + 1) % 8
			var p00: Vector3 = r0[i]
			var p10: Vector3 = r0[j]
			var p11: Vector3 = r1[j]
			var p01: Vector3 = r1[i]
			var mid := (p00 + p10 + p11 + p01) * 0.25
			var edge_u := p10 - p00
			var edge_v := p01 - p00
			var n := edge_v.cross(edge_u)
			if n.length_squared() < 1e-10:
				continue
			n = n.normalized()
			if n.dot(mid - center) < 0.0:
				n = -n
			quad_oriented(
				p00, p10, p11, p01, n,
				Vector2(0.0, 1.0), Vector2(1.0, 1.0), Vector2(1.0, 0.0), Vector2(0.0, 0.0),
				c0, c0, c1, c1
			)

	# Top & bottom octagonal caps
	var ny := basis.y.normalized()
	var top_ring: Array = ring_pts[3]
	var top_center := center + ny * hy
	var ct := _lin(tint.lightened(0.05), ao_top)
	for i in range(8):
		var j := (i + 1) % 8
		tri_oriented(
			top_center, top_ring[i], top_ring[j], ny,
			Vector2(0.5, 0.5), Vector2(0.0, 0.0), Vector2(1.0, 0.0),
			ct, ct, ct
		)

	var bot_ring: Array = ring_pts[0]
	var bot_center := center - ny * hy
	var cb := _lin(tint.darkened(0.12), ao_bottom * 0.80)
	for i in range(8):
		var j := (i + 1) % 8
		tri_oriented(
			bot_center, bot_ring[j], bot_ring[i], -ny,
			Vector2(0.5, 0.5), Vector2(0.0, 0.0), Vector2(1.0, 0.0),
			cb, cb, cb
		)

## Smooth turned / lathed surface of revolution around local +Y.
## `profile` is an Array of Vector2(radius, y_height).
func lathe(
	origin: Vector3,
	profile: Array[Vector2],
	sides: int,
	tint: Color,
	basis: Basis = Basis.IDENTITY,
	ao_bottom: float = 0.85,
	ao_top: float = 1.0,
	cap_ends: bool = true
) -> void:
	if profile.size() < 2:
		return
	var segs := maxi(sides, 5)
	var min_y := profile[0].y
	var max_y := profile[profile.size() - 1].y
	var span_y := maxf(absf(max_y - min_y), 0.001)

	var ring_normals: Array[Vector2] = []
	for k in range(profile.size()):
		var prev := profile[maxi(k - 1, 0)]
		var next := profile[mini(k + 1, profile.size() - 1)]
		var tangent := next - prev
		# Outward 2D normal from (dr, dy) is (dy, -dr)
		var rn := Vector2(tangent.y, -tangent.x)
		if rn.length_squared() < 1e-8:
			rn = Vector2(1.0, 0.0)
		else:
			rn = rn.normalized()
		ring_normals.append(rn)

	for k in range(profile.size() - 1):
		var r0 := profile[k].x
		var y0 := profile[k].y
		var r1 := profile[k + 1].x
		var y1 := profile[k + 1].y
		var t0 := clampf((y0 - min_y) / span_y, 0.0, 1.0)
		var t1 := clampf((y1 - min_y) / span_y, 0.0, 1.0)
		var col0 := _lin(tint, lerpf(ao_bottom, ao_top, t0))
		var col1 := _lin(tint, lerpf(ao_bottom, ao_top, t1))

		for i in range(segs):
			var a0 := TAU * float(i) / float(segs)
			var a1 := TAU * float(i + 1) / float(segs)
			var dir0 := Vector3(cos(a0), 0.0, sin(a0))
			var dir1 := Vector3(cos(a1), 0.0, sin(a1))

			var p00 := origin + basis * (dir0 * r0 + Vector3(0.0, y0, 0.0))
			var p10 := origin + basis * (dir1 * r0 + Vector3(0.0, y0, 0.0))
			var p11 := origin + basis * (dir1 * r1 + Vector3(0.0, y1, 0.0))
			var p01 := origin + basis * (dir0 * r1 + Vector3(0.0, y1, 0.0))

			var rn0 := ring_normals[k]
			var rn1 := ring_normals[k + 1]
			var n00 := (basis * (dir0 * rn0.x + Vector3(0.0, rn0.y, 0.0))).normalized()
			var n10 := (basis * (dir1 * rn0.x + Vector3(0.0, rn0.y, 0.0))).normalized()
			var n11 := (basis * (dir1 * rn1.x + Vector3(0.0, rn1.y, 0.0))).normalized()
			var n01 := (basis * (dir0 * rn1.x + Vector3(0.0, rn1.y, 0.0))).normalized()
			var n_avg := n00 + n10 + n11 + n01
			if n_avg.length_squared() < 1e-8:
				n_avg = basis * ((dir0 + dir1) * 0.5)
			n_avg = n_avg.normalized()

			var u0 := float(i) / float(segs)
			var u1 := float(i + 1) / float(segs)
			if r0 > 0.0002:
				tri_smooth(p00, p10, p11, n00, n10, n11, n_avg, Vector2(u0, 1.0 - t0), Vector2(u1, 1.0 - t0), Vector2(u1, 1.0 - t1), col0, col0, col1)
			if r1 > 0.0002:
				tri_smooth(p00, p11, p01, n00, n11, n01, n_avg, Vector2(u0, 1.0 - t0), Vector2(u1, 1.0 - t1), Vector2(u0, 1.0 - t1), col0, col1, col1)

	if cap_ends:
		var ny := basis.y.normalized()
		if profile[0].x > 0.001:
			var cb := _lin(tint.darkened(0.10), ao_bottom * 0.82)
			var bc := origin + ny * profile[0].y
			for i in range(segs):
				var a0 := TAU * float(i) / float(segs)
				var a1 := TAU * float(i + 1) / float(segs)
				var p0 := origin + basis * Vector3(cos(a0) * profile[0].x, profile[0].y, sin(a0) * profile[0].x)
				var p1 := origin + basis * Vector3(cos(a1) * profile[0].x, profile[0].y, sin(a1) * profile[0].x)
				tri_oriented(bc, p0, p1, -ny, Vector2(0.5, 0.5), Vector2(0.0, 0.0), Vector2(1.0, 0.0), cb, cb, cb)
		var last := profile[profile.size() - 1]
		if last.x > 0.001:
			var ct := _lin(tint.lightened(0.04), ao_top)
			var tc := origin + ny * last.y
			for i in range(segs):
				var a0 := TAU * float(i) / float(segs)
				var a1 := TAU * float(i + 1) / float(segs)
				var p0 := origin + basis * Vector3(cos(a0) * last.x, last.y, sin(a0) * last.x)
				var p1 := origin + basis * Vector3(cos(a1) * last.x, last.y, sin(a1) * last.x)
				tri_oriented(tc, p1, p0, ny, Vector2(0.5, 0.5), Vector2(0.0, 0.0), Vector2(1.0, 0.0), ct, ct, ct)

## Cylinder/rod between points a and b.
func rod(a: Vector3, b: Vector3, r0: float, r1: float, tint: Color, sides: int = 8, ao_a: float = 0.88, ao_b: float = 0.96) -> void:
	var delta := b - a
	var length := delta.length()
	if length < 0.0005:
		return
	var y_axis := delta / length
	var ref := Vector3.RIGHT if absf(y_axis.x) < 0.85 else Vector3.FORWARD
	var x_axis := y_axis.cross(ref).normalized()
	var z_axis := x_axis.cross(y_axis).normalized()
	var basis := Basis(x_axis, y_axis, z_axis)
	var prof: Array[Vector2] = [Vector2(r0, 0.0), Vector2(r1, length)]
	lathe(a, prof, sides, tint, basis, ao_a, ao_b, true)

## Semicircular arched molding or wall reveal centered at `center` in XY plane, extruded along Z.
func arch_band(
	center: Vector3,
	inner_r: float,
	outer_r: float,
	depth: float,
	segments: int,
	tint: Color,
	ao_inner: float = 0.80,
	ao_outer: float = 0.98,
	start_angle: float = 0.0,
	end_angle: float = PI
) -> void:
	var hz := depth * 0.5
	var c_in := _lin(tint.darkened(0.05), ao_inner)
	var c_out := _lin(tint, ao_outer)
	var c_front := _lin(tint.lightened(0.03), ao_outer)

	for i in range(segments):
		var a0 := lerpf(start_angle, end_angle, float(i) / float(segments))
		var a1 := lerpf(start_angle, end_angle, float(i + 1) / float(segments))
		var d0 := Vector3(cos(a0), sin(a0), 0.0)
		var d1 := Vector3(cos(a1), sin(a1), 0.0)
		var d_mid := (d0 + d1).normalized()

		var i0f := center + d0 * inner_r + Vector3(0.0, 0.0, hz)
		var i1f := center + d1 * inner_r + Vector3(0.0, 0.0, hz)
		var o0f := center + d0 * outer_r + Vector3(0.0, 0.0, hz)
		var o1f := center + d1 * outer_r + Vector3(0.0, 0.0, hz)

		var i0b := center + d0 * inner_r - Vector3(0.0, 0.0, hz)
		var i1b := center + d1 * inner_r - Vector3(0.0, 0.0, hz)
		var o0b := center + d0 * outer_r - Vector3(0.0, 0.0, hz)
		var o1b := center + d1 * outer_r - Vector3(0.0, 0.0, hz)

		var u0 := Vector2(0.0, 1.0)
		var u1 := Vector2(1.0, 1.0)
		var u2 := Vector2(1.0, 0.0)
		var u3 := Vector2(0.0, 0.0)

		# Front (+Z), Back (-Z), Inner arch soffit (-d_mid), Outer rim (+d_mid)
		quad_oriented(i0f, o0f, o1f, i1f, Vector3.BACK, u0, u1, u2, u3, c_in, c_front, c_front, c_in)
		quad_oriented(o0b, i0b, i1b, o1b, Vector3.FORWARD, u0, u1, u2, u3, c_out, c_in, c_in, c_out)
		quad_oriented(i0b, i0f, i1f, i1b, -d_mid, u0, u1, u2, u3, c_in, c_out, c_out, c_in)
		quad_oriented(o0f, o0b, o1b, o1f, d_mid, u0, u1, u2, u3, c_out, c_out, c_out, c_out)

## Double-sided organic petal or leaf blade for wildflowers & window greenery.
func petal(base: Vector3, tip: Vector3, side: Vector3, tint: Color, ao_base: float = 0.78) -> void:
	var d := tip - base
	var mid := base + d * 0.56
	var left := mid - side
	var right := mid + side
	var n := d.cross(side)
	if n.length_squared() < 1e-8:
		n = Vector3.UP
	else:
		n = n.normalized()
	var c_base := _lin(tint.darkened(0.08), ao_base)
	var c_tip := _lin(tint.lightened(0.08), 1.0)
	var u0 := Vector2(0.5, 1.0)
	var u1 := Vector2(0.0, 0.4)
	var u2 := Vector2(1.0, 0.4)
	var u3 := Vector2(0.5, 0.0)
	# Emit both sides so leaves/petals work cleanly with cull_back!
	tri_oriented(base, left, right, n, u0, u1, u2, c_base, c_tip, c_tip)
	tri_oriented(left, tip, right, n, u1, u3, u2, c_tip, c_tip, c_tip)
	tri_oriented(base, right, left, -n, u0, u2, u1, c_base, c_tip, c_tip)
	tri_oriented(right, tip, left, -n, u2, u3, u1, c_tip, c_tip, c_tip)

func commit(parent: Node3D, node_name: String, material: Material, cast_shadows: bool = true) -> MeshInstance3D:
	if _tri_count == 0:
		return null
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = _st.commit()
	mi.material_override = material
	if not cast_shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi
