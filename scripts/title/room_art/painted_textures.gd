extends RefCounted

## Generates lightweight, painterly procedural ImageTextures for story props
## (airmail envelopes with postmarks and the floating-islands sky-route map).

static func _blend(dst: Color, src: Color, alpha: float) -> Color:
	return dst.lerp(src, clampf(alpha, 0.0, 1.0))

static func _fill_circle(img: Image, cx: float, cy: float, r: float, col: Color, alpha: float = 1.0) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var x0 := maxi(0, int(floor(cx - r - 1.0)))
	var x1 := mini(w - 1, int(ceil(cx + r + 1.0)))
	var y0 := maxi(0, int(floor(cy - r - 1.0)))
	var y1 := mini(h - 1, int(ceil(cy + r + 1.0)))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var d := Vector2(float(x) - cx, float(y) - cy).length()
			if d <= r + 0.8:
				var aa := clampf(r + 0.8 - d, 0.0, 1.0) * alpha
				img.set_pixel(x, y, _blend(img.get_pixel(x, y), col, aa))

static func _stroke_ring(img: Image, cx: float, cy: float, r: float, thick: float, col: Color, alpha: float = 0.75) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var outer := r + thick + 1.0
	var x0 := maxi(0, int(floor(cx - outer)))
	var x1 := mini(w - 1, int(ceil(cx + outer)))
	var y0 := maxi(0, int(floor(cy - outer)))
	var y1 := mini(h - 1, int(ceil(cy + outer)))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var d := absf(Vector2(float(x) - cx, float(y) - cy).length() - r)
			if d <= thick + 0.7:
				var aa := clampf((thick + 0.7 - d) / 0.9, 0.0, 1.0) * alpha
				img.set_pixel(x, y, _blend(img.get_pixel(x, y), col, aa))

static func _draw_line(img: Image, a: Vector2, b: Vector2, thick: float, col: Color, alpha: float = 0.85) -> void:
	var dist := a.distance_to(b)
	var steps := maxi(1, int(ceil(dist * 1.6)))
	for i in range(steps + 1):
		var p := a.lerp(b, float(i) / float(steps))
		_fill_circle(img, p.x, p.y, thick * 0.5, col, alpha)

static func _draw_island_blob(img: Image, center: Vector2, rx: float, ry: float, seed_val: float, fill_col: Color, hill_col: Color, shore_col: Color, outline_col: Color) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var margin := maxf(rx, ry) * 1.45 + 5.0
	var x0 := maxi(0, int(floor(center.x - margin)))
	var x1 := mini(w - 1, int(ceil(center.x + margin)))
	var y0 := maxi(0, int(floor(center.y - margin)))
	var y1 := mini(h - 1, int(ceil(center.y + margin)))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var dv := Vector2((float(x) - center.x) / rx, (float(y) - center.y) / ry)
			var ang := atan2(dv.y, dv.x)
			var wobble := (
				1.0
				+ 0.19 * sin(ang * 2.0 + seed_val)
				+ 0.14 * cos(ang * 3.0 - seed_val * 1.7)
				+ 0.08 * sin(ang * 5.0 + seed_val * 2.3)
			)
			var r_norm := dv.length() / wobble
			if r_norm <= 1.24:
				var cur := img.get_pixel(x, y)
				if r_norm > 1.05:
					# Soft turquoise cloud-shore halo
					var halo := clampf((1.24 - r_norm) / 0.19, 0.0, 1.0) * 0.34
					img.set_pixel(x, y, _blend(cur, shore_col, halo))
				elif r_norm > 0.93:
					# Hand-inked organic coastline
					img.set_pixel(x, y, _blend(cur, outline_col, 0.72))
				else:
					# Warm grassy interior with gentle sunlit ridge highlight
					var ridge := clampf(0.55 - dv.y * 0.42 - dv.x * 0.25, 0.0, 1.0)
					var col := fill_col.lerp(hill_col, ridge * 0.65)
					if r_norm > 0.78:
						col = col.lerp(Color("d7c294"), 0.32)
					img.set_pixel(x, y, _blend(cur, col, 0.94))

static func create_airmail_texture() -> ImageTexture:
	var w := 256
	var h := 160
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)

	var paper := Color("f3ead6")
	var paper_edge := Color("dfd0b3")
	var red := Color("c64338")
	var blue := Color("3b6da0")
	var ink := Color("4a3b30")
	var stamp_bg := Color("639ed0")
	var stamp_cloud := Color("f8f1e2")

	for y in range(h):
		var vy := float(y) / float(h - 1)
		for x in range(w):
			var vx := float(x) / float(w - 1)
			var edge := minf(minf(vx, 1.0 - vx), minf(vy, 1.0 - vy))
			var grain := sin(vx * 73.0 + vy * 31.0) * 0.014 + cos(vx * 29.0 - vy * 57.0) * 0.011
			var c := paper_edge.lerp(paper, clampf(edge * 9.0, 0.0, 1.0))
			c = Color(clampf(c.r + grain, 0.0, 1.0), clampf(c.g + grain * 0.9, 0.0, 1.0), clampf(c.b + grain * 0.8, 0.0, 1.0))

			# Classic diagonal red & blue airmail border bands
			var on_border := (x < 10 or x >= w - 10 or y < 10 or y >= h - 10) and (x >= 3 and x < w - 3 and y >= 3 and y < h - 3)
			if on_border:
				var stripe := int(floor(float(x + y) / 11.0)) % 4
				if stripe == 0:
					c = c.lerp(red, 0.90)
				elif stripe == 2:
					c = c.lerp(blue, 0.88)
			img.set_pixel(x, y, c)

	# Postage stamp in top-right corner
	for y in range(21, 59):
		for x in range(197, 233):
			var inner := (x >= 200 and x < 230 and y >= 24 and y < 56)
			var col := stamp_bg if inner else Color("f7f1e3")
			if inner and y > 41:
				col = stamp_bg.lerp(stamp_cloud, 0.72)
			elif inner and Vector2(float(x) - 214.0, float(y) - 34.0).length() < 6.8:
				col = stamp_cloud
			img.set_pixel(x, y, col)

	# Circular postmark & wavy cancellation lines overlapping the stamp
	_stroke_ring(img, 188.0, 44.0, 17.5, 1.35, ink, 0.64)
	_stroke_ring(img, 188.0, 44.0, 11.5, 1.0, ink, 0.52)
	for row in range(3):
		var base_y := 34.0 + float(row) * 8.0
		for sx in range(145, 176):
			var wy := base_y + sin(float(sx) * 0.34) * 2.2
			_fill_circle(img, float(sx), wy, 0.95, ink, 0.54)

	# Handwritten address lines in warm sepia ink (clearly readable even in sunlight)
	for row in range(3):
		var ly := 82.0 + float(row) * 18.0
		var lx_end := 190.0 - float(row) * 22.0
		_draw_line(img, Vector2(66.0, ly), Vector2(lx_end, ly), 2.2, ink, 0.68)
		var cx := 70.0
		while cx < lx_end - 8.0:
			var seg := 7.0 + fmod(cx * 1.7 + float(row) * 5.0, 9.0)
			var jitter := sin(cx * 0.45 + float(row)) * 2.2
			_draw_line(img, Vector2(cx, ly - 3.2), Vector2(cx + seg, ly - 3.2 + jitter), 1.6, ink, 0.50)
			cx += seg + 4.5

	# Tiny sender lines in upper-left
	_draw_line(img, Vector2(24.0, 29.0), Vector2(82.0, 29.0), 1.7, ink, 0.54)
	_draw_line(img, Vector2(24.0, 39.0), Vector2(66.0, 39.0), 1.5, ink, 0.46)

	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func create_route_map_texture() -> ImageTexture:
	var w := 360
	var h := 280
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)

	var parchment := Color("f0e1c2")
	var edge_tan := Color("d2b688")
	var sea_wash := Color("cbe0e5")
	var shore_glow := Color("e4f0ec")
	var land_sage := Color("8ca972")
	var land_sun := Color("b4c786")
	var outline := Color("6a5640")
	var route_red := Color("c1463a")
	var ink := Color("5e4a39")
	var cloud_tint := Color("f8f2e4")

	# Warm antique parchment with organic sky-sea watercolor wash & soft deckle border
	for y in range(h):
		var vy := float(y) / float(h - 1)
		for x in range(w):
			var vx := float(x) / float(w - 1)
			var border_d := minf(minf(vx, 1.0 - vx), minf(vy, 1.0 - vy))
			var grain := (
				sin(vx * 64.0 + vy * 29.0) * 0.015
				+ cos(vx * 27.0 - vy * 53.0) * 0.013
				+ sin((vx + vy) * 19.0) * 0.012
			)
			var c := edge_tan.lerp(parchment, clampf(border_d * 8.5, 0.0, 1.0))
			if x > 18 and x < w - 18 and y > 18 and y < h - 18:
				var radial := Vector2((vx - 0.5) * 1.15, (vy - 0.5) * 1.15).length()
				var wash := clampf((0.68 - radial) * 1.2, 0.10, 0.55)
				wash += 0.08 * sin(vx * 6.5 + vy * 4.2)
				c = c.lerp(sea_wash, clampf(wash, 0.0, 0.62))

			# Delicate warm parchment cartouche double border
			if (x == 14 or x == w - 15 or y == 14 or y == h - 15) and x >= 14 and x <= w - 15 and y >= 14 and y <= h - 15:
				c = c.lerp(ink, 0.58)
			elif (x == 19 or x == w - 20 or y == 19 or y == h - 20) and x >= 19 and x <= w - 20 and y >= 19 and y <= h - 20:
				c = c.lerp(ink, 0.28)
			c = Color(clampf(c.r + grain, 0.0, 1.0), clampf(c.g + grain * 0.9, 0.0, 1.0), clampf(c.b + grain * 0.8, 0.0, 1.0))
			img.set_pixel(x, y, c)

	# Soft hand-painted cloud puffs drifting in the chart margins
	var cloud_puffs := [
		[Vector2(66.0, 232.0), 20.0], [Vector2(86.0, 236.0), 15.0], [Vector2(50.0, 238.0), 13.0],
		[Vector2(292.0, 56.0), 18.0], [Vector2(310.0, 62.0), 13.0], [Vector2(276.0, 62.0), 12.0],
		[Vector2(288.0, 226.0), 16.0], [Vector2(304.0, 232.0), 12.0],
	]
	for cp in cloud_puffs:
		var pt: Vector2 = cp[0]
		var r: float = cp[1]
		_fill_circle(img, pt.x, pt.y, r, cloud_tint, 0.42)

	# Very faint compass rhumb rays radiating gently from the upper-left compass rose
	var comp := Vector2(64.0, 66.0)
	for ray_i in range(8):
		var a := TAU * float(ray_i) / 8.0
		var end_p := comp + Vector2(cos(a), sin(a)) * 220.0
		_draw_line(img, comp, end_p, 0.8, ink, 0.10)

	# Organic archipelago floating islands (Origin Post Office, Emerald Forest, Farwind Windmill Isle + 2 islets)
	_draw_island_blob(img, Vector2(104.0, 186.0), 38.0, 27.0, 1.1, land_sage, land_sun, shore_glow, outline)
	_draw_island_blob(img, Vector2(198.0, 96.0), 34.0, 25.0, 2.7, Color("729a68"), Color("9ab97b"), shore_glow, outline)
	_draw_island_blob(img, Vector2(274.0, 166.0), 28.0, 22.0, 4.3, Color("9ab06f"), Color("d2c37c"), shore_glow, outline)
	# Two tiny stepping-stone sky islets
	_draw_island_blob(img, Vector2(154.0, 146.0), 10.0, 7.5, 0.6, land_sage, land_sun, shore_glow, outline)
	_draw_island_blob(img, Vector2(242.0, 122.0), 9.0, 6.5, 3.2, land_sage, land_sun, shore_glow, outline)

	# Graceful curved dashed crimson airship flight routes (non-triangular organic arcs!)
	var legs := [
		[Vector2(106.0, 178.0), Vector2(132.0, 118.0), Vector2(192.0, 98.0)],
		[Vector2(204.0, 98.0), Vector2(256.0, 102.0), Vector2(272.0, 158.0)],
		[Vector2(268.0, 174.0), Vector2(206.0, 222.0), Vector2(114.0, 194.0)],
	]
	for leg in legs:
		var p0: Vector2 = leg[0]
		var p1: Vector2 = leg[1]
		var p2: Vector2 = leg[2]
		for step in range(24):
			if step % 2 == 1:
				continue
			var t0 := float(step) / 24.0
			var t1 := float(step + 1) / 24.0
			var q0 := p0.lerp(p1, t0).lerp(p1.lerp(p2, t0), t0)
			var q1 := p0.lerp(p1, t1).lerp(p1.lerp(p2, t1), t1)
			_draw_line(img, q0, q1, 2.2, route_red, 0.80)

	# Tiny hand-drawn landmarks: red post-office roof on Origin, pine tufts on Forest, windmill cross on Windmill Isle
	_fill_circle(img, 102.0, 182.0, 4.8, route_red, 0.92)
	_fill_circle(img, 102.0, 182.0, 2.0, Color("fff6e0"), 0.95)
	_fill_circle(img, 195.0, 94.0, 4.4, Color("476b48"), 0.88)
	_fill_circle(img, 203.0, 97.0, 3.6, Color("476b48"), 0.85)
	_draw_line(img, Vector2(269.0, 160.0), Vector2(279.0, 170.0), 1.8, ink, 0.85)
	_draw_line(img, Vector2(279.0, 160.0), Vector2(269.0, 170.0), 1.8, ink, 0.85)
	_fill_circle(img, 274.0, 165.0, 2.8, route_red, 0.90)

	# Tiny sketched airship silhouette midway along upper route
	var ship := Vector2(154.0, 120.0)
	_fill_circle(img, ship.x, ship.y, 4.5, Color("f6efe0"), 0.92)
	_fill_circle(img, ship.x + 4.0, ship.y - 1.0, 3.8, Color("f6efe0"), 0.92)
	_stroke_ring(img, ship.x + 2.0, ship.y - 0.5, 5.2, 0.9, ink, 0.65)

	# Delicate 8-point nautical compass rose in upper-left
	_stroke_ring(img, comp.x, comp.y, 20.0, 1.2, ink, 0.55)
	_stroke_ring(img, comp.x, comp.y, 14.5, 0.8, ink, 0.35)
	_draw_line(img, comp + Vector2(0.0, -25.0), comp + Vector2(0.0, 25.0), 1.8, ink, 0.72)
	_draw_line(img, comp + Vector2(-23.0, 0.0), comp + Vector2(23.0, 0.0), 1.6, ink, 0.66)
	_draw_line(img, comp + Vector2(-13.0, -13.0), comp + Vector2(13.0, 13.0), 1.1, ink, 0.45)
	_draw_line(img, comp + Vector2(-13.0, 13.0), comp + Vector2(13.0, -13.0), 1.1, ink, 0.45)
	_fill_circle(img, comp.x, comp.y - 21.0, 3.0, route_red, 0.88)

	# Small hand-ruled title banner bar at bottom-right corner
	_draw_line(img, Vector2(226.0, 246.0), Vector2(328.0, 246.0), 1.6, ink, 0.48)
	_draw_line(img, Vector2(242.0, 253.0), Vector2(312.0, 253.0), 1.2, ink, 0.36)

	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func create_woven_rug_texture() -> ImageTexture:
	# Hand-woven artisan braided round/oval rug (warm oat, terracotta, dusty teal, sage)
	# with calm center tones that naturally support light bottom-center typography.
	var size := 256
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)

	var col_oat := Color("c9b798")
	var col_oat_dark := Color("b49e7c")
	var col_terra := Color("a85c48")
	var col_teal := Color("4f7b7b")
	var col_sage := Color("768d6c")
	var col_cream := Color("dfd0b3")

	var half := float(size) * 0.5
	for y in range(size):
		var dy := (float(y) + 0.5 - half) / half
		for x in range(size):
			var dx := (float(x) + 0.5 - half) / half
			var r := sqrt(dx * dx + dy * dy)
			var ang := atan2(dy, dx)
			# Soft woven edge scallops
			var edge_r := 0.96 + 0.012 * sin(ang * 44.0)
			if r > edge_r:
				img.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
				continue

			# Braided weave grain along concentric rings & radial stitches
			var ring_wave := sin(r * 130.0) * 0.5 + 0.5
			var stitch := sin(ang * floor(maxf(r * 58.0, 8.0)) + r * 26.0) * 0.5 + 0.5
			var weave := (ring_wave * 0.55 + stitch * 0.45) - 0.5

			var col := col_oat
			if r < 0.24:
				col = col_oat_dark.lerp(col_oat, r / 0.24)
			elif r < 0.30:
				col = col_teal
			elif r < 0.58:
				# Calm textured warm center with subtle radial diamond weave
				var pat := sin(ang * 16.0) * sin((r - 0.30) * 28.0)
				col = col_oat.lerp(col_oat_dark, 0.35 + pat * 0.16)
			elif r < 0.65:
				col = col_terra
			elif r < 0.72:
				# Delicate woven diamond motif band
				var dmod := absf(fmod((ang + PI) * 18.0 / TAU, 1.0) - 0.5) * 2.0
				var rmod := absf((r - 0.685) / 0.035)
				col = col_cream if (dmod + rmod < 0.85) else col_teal
			elif r < 0.80:
				col = col_sage
			elif r < 0.88:
				col = col_oat_dark
			elif r < 0.93:
				col = col_terra.darkened(0.08)
			else:
				col = col_cream.darkened(0.10)

			# Apply subtle tactile woven light/dark fiber variation + soft edge shadow
			col = Color(
				clampf(col.r * (1.0 + weave * 0.14), 0.0, 1.0),
				clampf(col.g * (1.0 + weave * 0.14), 0.0, 1.0),
				clampf(col.b * (1.0 + weave * 0.13), 0.0, 1.0),
				clampf((edge_r - r) * 35.0, 0.0, 1.0)
			)
			img.set_pixel(x, y, col)

	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func create_soft_shadow_texture() -> ImageTexture:
	# Smooth radial feathered contact shadow (zero hard disc border on the floor).
	var size := 64
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var half := float(size) * 0.5
	for y in range(size):
		var dy := (float(y) + 0.5 - half) / half
		for x in range(size):
			var dx := (float(x) + 0.5 - half) / half
			var r2 := dx * dx + dy * dy
			var falloff := pow(clampf(1.0 - r2, 0.0, 1.0), 2.3)
			img.set_pixel(x, y, Color(0.14, 0.18, 0.30, falloff))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func create_scenic_photo_texture(variant: int) -> ImageTexture:
	# Tiny hand-painted early-summer island landscape postcard (0=Windmill, 1=Forest Stream, 2=Cloud Sea).
	var w := 96
	var h := 72
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	var border := Color("f4ead6")
	for y in range(h):
		var vy := float(y) / float(h - 1)
		for x in range(w):
			var vx := float(x) / float(w - 1)
			if x < 5 or x >= w - 5 or y < 5 or y >= h - 7:
				img.set_pixel(x, y, border)
				continue
			var c: Color
			if variant == 0:
				# Sunny blue sky + rolling green Windmill Meadow hill + white windmill hint
				if vy < 0.52 + 0.06 * sin(vx * 4.5):
					c = Color("6bb4eb").lerp(Color("c6e6fa"), vy * 1.4)
				else:
					c = Color("7fb55c").lerp(Color("5d9148"), clampf((vy - 0.52) * 2.2, 0.0, 1.0))
			elif variant == 1:
				# Emerald forest canopy + sunlit turquoise creek
				if vy < 0.38:
					c = Color("78bce8").lerp(Color("bfe4f5"), vy * 2.0)
				elif absf(vx - 0.52 - 0.10 * sin(vy * 8.0)) < 0.09 + (vy - 0.38) * 0.22:
					c = Color("5fbcd6").lerp(Color("9ee2ee"), vy)
				else:
					c = Color("4f844c").lerp(Color("6fa357"), sin(vx * 9.0 + vy * 5.0) * 0.5 + 0.5)
			else:
				# Golden morning sun over billowing summer clouds
				c = Color("5fa6e3").lerp(Color("fbe0b0"), clampf(vy * 1.15, 0.0, 1.0))
				if vy > 0.56 + 0.07 * sin(vx * 7.5):
					c = Color("faf1dc").lerp(Color("bcd7ee"), clampf((vy - 0.62) * 2.4, 0.0, 1.0))
			img.set_pixel(x, y, c)

	if variant == 0:
		_fill_circle(img, 28.0, 22.0, 8.0, Color("faf4e6"), 0.85)
		_fill_circle(img, 36.0, 24.0, 6.0, Color("faf4e6"), 0.85)
		# Tiny white windmill tower & sails
		_draw_line(img, Vector2(64.0, 44.0), Vector2(64.0, 27.0), 4.5, Color("f6efe0"), 0.95)
		_draw_line(img, Vector2(56.0, 22.0), Vector2(72.0, 34.0), 1.8, Color("8a5d3e"), 0.90)
		_draw_line(img, Vector2(72.0, 22.0), Vector2(56.0, 34.0), 1.8, Color("8a5d3e"), 0.90)
	elif variant == 1:
		_fill_circle(img, 24.0, 30.0, 11.0, Color("487846"), 0.88)
		_fill_circle(img, 74.0, 28.0, 12.0, Color("578c4e"), 0.88)
	else:
		_fill_circle(img, 50.0, 30.0, 7.5, Color("fff6d2"), 0.92)
		_fill_circle(img, 32.0, 44.0, 10.0, Color("fff7e6"), 0.85)
		_fill_circle(img, 66.0, 46.0, 11.0, Color("fff7e6"), 0.85)

	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
