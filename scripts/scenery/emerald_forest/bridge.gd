extends RefCounted
## Forest timber bridges: the east cloud bridge from Windbell Meadow and the mossy brook bridge.

const Route := preload("res://scripts/scenery/emerald_forest/route.gd")
const Batch := preload("res://scripts/scenery/paint_batch.gd")

const CEDAR := Color("7a533c")
const PLANK_A := Color("b98759")
const PLANK_B := Color("d5a774")
const MOSS_STONE := Color("8ea198")
const LEAF_FLAG := Color("3d9a6a")
const LEAF_GOLD := Color("e6c15a")
const ROPE := Color("e6cfa0")
const LANTERN_GLASS := Color("d9f8dc")

static func build_cloud_bridge(land: Node3D, paint: Material) -> void:
	var b := Batch.new()
	var start := Vector3(Route.START.x, Route.ENTRY_Y, Route.START.y)
	var end := Vector3(Route.END.x, Route.BASE + 0.012, Route.END.y)
	var axis := (end - start).slide(Vector3.UP).normalized()
	var side := axis.cross(Vector3.UP)
	# Level out before stepping onto the forest rim so there is no vertical lip.
	var landing := end - axis * 2.45

	for pair in [[start, landing], [landing, end]]:
		var a: Vector3 = pair[0]
		var z: Vector3 = pair[1]
		var length := a.distance_to(z)
		var along := a.direction_to(z)
		var up := side.cross(along)
		var frame := Basis(side, up, -along)
		var mid := a.lerp(z, 0.5)

		var deck := StaticBody3D.new()
		deck.name = "EmeraldBridgeDeck"
		deck.collision_layer = 3
		land.add_child(deck, true)
		Route.box(deck, mid - up * 0.105, Vector3(2.64, 0.21, length + 0.02), frame)

		var boards := ceili(length / 0.34)
		for i in boards:
			var p := a.lerp(z, (i + 0.5) / boards)
			var col := PLANK_A.lerp(PLANK_B, 0.5 + 0.45 * sin(i * 4.3 + 0.7))
			b.box(p - up * 0.068, Vector3(2.64, 0.136, length / boards - 0.01), col, frame)
			for sx: float in [-1.0, 1.0]:
				b.box(p + side * sx * 1.02, Vector3(0.042, 0.01, 0.042), Color("5d4337"), frame)

		var rails := StaticBody3D.new()
		rails.name = "EmeraldBridgeRails"
		land.add_child(rails, true)
		var spans := maxi(2, roundi(length / 1.62))
		for x: float in [-1.22, 1.22]:
			var offset := side * x
			Route.box(rails, mid + offset + up * 0.56, Vector3(0.16, 1.24, length + 0.02), frame)
			b.box(mid + offset - up * 0.16, Vector3(0.22, 0.22, length), CEDAR, frame)
			for i in spans + 1:
				var p := a.lerp(z, float(i) / spans) + offset
				if i < spans or z == end:
					var post_h := 1.46 if (i == 0 or i == spans) else 1.28
					b.box(p + Vector3.UP * (post_h * 0.5 - 0.28), Vector3(0.15, post_h, 0.15), CEDAR, frame)
					b.box(p + Vector3.UP * (post_h - 0.26), Vector3(0.20, 0.07, 0.20), PLANK_B, frame)
					# Small hanging lantern box on abutment posts.
					if (i == 0 and a == start) or (i == spans and z == end):
						var lamp_p := p + Vector3.UP * (post_h - 0.08)
						b.box(lamp_p, Vector3(0.18, 0.22, 0.18), LANTERN_GLASS, frame)
						b.box(lamp_p + Vector3.UP * 0.13, Vector3(0.24, 0.06, 0.24), Color("3c6e58"), frame)
				if i == spans:
					break
				var q := p + along * (length / spans)
				for h: float in [0.44, 0.90]:
					var m := p.lerp(q, 0.5) + Vector3.UP * (h - 0.05)
					b.pole(p + Vector3.UP * h, m, 0.036, 0.036, ROPE, 5)
					b.pole(m, q + Vector3.UP * h, 0.036, 0.036, ROPE, 5)
					if h > 0.85 and i % 2 == 0:
						var banner := LEAF_FLAG if i % 4 == 0 else LEAF_GOLD
						b.triangle(m - along * 0.15, m + along * 0.15, m - Vector3.UP * 0.30, banner)

	# Forest leaf wayfinder posts guiding from the east meadow lookout to the bridge.
	for v in [Vector2(16.35, 6.28), Vector2(17.92, 6.32), Vector2(30.85, 2.75)]:
		var y: float = land.get_surface_height(v.x, v.y) if v.x < 22.0 else Route.BASE + Route.terrace_height(v - Route.CENTER)
		var p := Vector3(v.x, y, v.y)
		b.pole(p - Vector3.UP * 0.12, p + Vector3.UP * 1.72, 0.068, 0.050, CEDAR)
		b.box(p + Vector3.UP * 0.08, Vector3(0.32, 0.18, 0.32), MOSS_STONE)
		var tip := p + Vector3.UP * 1.56
		b.quad(tip, tip + Vector3(0.66, 0.05, -0.18), tip + Vector3(0.54, -0.28, -0.15), tip - Vector3.UP * 0.30, LEAF_FLAG)
		b.leaf(tip + Vector3(0.14, -0.16, -0.02), tip + Vector3(0.46, -0.06, -0.10), Vector3(0.0, 0.09, 0.0), Color("eaf8cf"))

	b.finish(land, "EmeraldFootbridge", paint)

static func build_brook_bridge(island: Node3D, paint: Material) -> void:
	# Low arched wooden footbridge spanning the stepped forest brook cleanly.
	var bz := Route.BROOK_CROSS_Z
	var bx := Route.brook_center_x(bz)
	var span := 4.1
	var width := 2.15
	var left_y := Route.terrace_height(Vector2(bx - span * 0.5, bz))
	var right_y := Route.terrace_height(Vector2(bx + span * 0.5, bz))
	var bank_y := (left_y + right_y) * 0.5
	var grade := right_y - left_y
	var arch_h := 0.36

	var bridge := Node3D.new()
	bridge.name = "ForestBrookBridge"
	bridge.position = Vector3(bx, bank_y - 0.06, bz)
	island.add_child(bridge)

	var body := StaticBody3D.new()
	body.name = "BrookBridgeDeck"
	body.collision_layer = 3
	bridge.add_child(body)

	var b := Batch.new()
	var count := 12
	for i in count:
		var t := float(i) / float(count - 1)
		var px := lerpf(-span * 0.5, span * 0.5, t)
		var py := sin(t * PI) * arch_h + grade * (t - 0.5)
		var slope := cos(t * PI) * (arch_h * PI / span) + grade / span
		var rot := Basis(Vector3.BACK, atan(slope))
		var col := PLANK_A if i % 2 == 0 else PLANK_B
		b.box(Vector3(px, py, 0.0), Vector3(span / float(count - 1) * 0.99, 0.13, width), col, rot)
		Route.box(body, Vector3(px, py - 0.03, 0.0), Vector3(span / float(count) * 1.24, 0.22, width), rot)

	# Side timber curbs & short carved posts
	for sz: float in [-1.0, 1.0]:
		var last := Vector3.ZERO
		for i in range(9):
			var t := float(i) / 8.0
			var px := lerpf(-span * 0.5, span * 0.5, t)
			var py := sin(t * PI) * arch_h + grade * (t - 0.5)
			var p := Vector3(px, py, sz * (width * 0.5 - 0.07))
			if i % 2 == 0:
				b.pole(p - Vector3.UP * 0.18, p + Vector3.UP * 0.62, 0.066, 0.056, CEDAR, 7)
				b.pole(p + Vector3.UP * 0.60, p + Vector3.UP * 0.67, 0.082, 0.066, PLANK_B, 7)
			if i > 0:
				var seg := p - last
				var mid := last.lerp(p, 0.5)
				var rot := Basis(Vector3.BACK, atan2(seg.y, seg.x))
				b.box(mid + Vector3.UP * 0.52, Vector3(seg.length() + 0.02, 0.082, 0.095), PLANK_B, rot)
				b.box(mid - Vector3.UP * 0.02, Vector3(seg.length() + 0.02, 0.18, 0.12), CEDAR, rot)
			last = p
		# Subtle low side collision so running across stays guided without snagging.
		Route.box(body, Vector3(0.0, arch_h * 0.5 + 0.44, sz * (width * 0.5 + 0.05)), Vector3(span, 0.85, 0.14))

	b.finish(bridge, "ForestBrookRails", paint)
