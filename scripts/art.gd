class_name Art
extends RefCounted
## Procedural placeholder art (no external assets needed).
## Replace later with real sprites; the game code only needs textures + "foot" points.

const TILE := 32
const TILE_COUNT := 10


static func _new(w: int, h: int) -> Image:
	return Image.create(w, h, false, Image.FORMAT_RGBA8)


static func _blend(img: Image, x: int, y: int, c: Color) -> void:
	if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
		return
	if c.a >= 0.999:
		img.set_pixel(x, y, c)
	else:
		img.set_pixel(x, y, img.get_pixel(x, y).blend(c))


static func rect(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	for yy in range(y, y + h):
		for xx in range(x, x + w):
			_blend(img, xx, yy, c)


static func ellipse(img: Image, cx: float, cy: float, rx: float, ry: float, c: Color) -> void:
	for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
		for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
			var dx := (x + 0.5 - cx) / rx
			var dy := (y + 0.5 - cy) / ry
			if dx * dx + dy * dy <= 1.0:
				_blend(img, x, y, c)


static func tri(img: Image, cx: float, top: float, bottom: float, half_w: float, light: Color, dark: Color) -> void:
	var span := maxf(1.0, bottom - top)
	for y in range(int(top), int(bottom) + 1):
		var k := (float(y) - top) / span
		var hw := half_w * k
		for x in range(int(cx - hw), int(cx + hw) + 1):
			_blend(img, x, y, light if float(x) < cx else dark)


static func speckle(img: Image, rng: RandomNumberGenerator, chance: float, amount: float) -> void:
	for y in img.get_height():
		for x in img.get_width():
			var p := img.get_pixel(x, y)
			if p.a > 0.9 and rng.randf() < chance:
				var k := 1.0 + (rng.randf() - 0.5) * 2.0 * amount
				img.set_pixel(x, y, Color(clampf(p.r * k, 0.0, 1.0), clampf(p.g * k, 0.0, 1.0), clampf(p.b * k, 0.0, 1.0), p.a))


# ---------------------------------------------------------------- tiles
static func _tile_base(img: Image, idx: int, base: Color, amp: float, rng: RandomNumberGenerator) -> void:
	var ox := idx * TILE
	for by in range(0, TILE, 2):
		for bx in range(0, TILE, 2):
			var j := (rng.randf() - 0.5) * 2.0 * amp
			var c := Color(clampf(base.r + j, 0.0, 1.0), clampf(base.g + j * 1.1, 0.0, 1.0), clampf(base.b + j * 0.6, 0.0, 1.0))
			for dy in 2:
				for dx in 2:
					img.set_pixel(ox + bx + dx, by + dy, c)


static func make_tile_atlas() -> Image:
	# indices: 0-2 grass, 3 dirt, 4-5 water, 6 bridge, 7 rock, 8 shore, 9 forest floor
	var img := _new(TILE * TILE_COUNT, TILE)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	_tile_base(img, 0, Color(0.38, 0.6, 0.2), 0.035, rng)
	_tile_base(img, 1, Color(0.34, 0.56, 0.18), 0.04, rng)
	_tile_base(img, 2, Color(0.4, 0.62, 0.21), 0.035, rng)
	_tile_base(img, 3, Color(0.62, 0.5, 0.3), 0.04, rng)
	_tile_base(img, 4, Color(0.12, 0.4, 0.74), 0.025, rng)
	_tile_base(img, 5, Color(0.14, 0.43, 0.77), 0.025, rng)
	_tile_base(img, 6, Color(0.5, 0.34, 0.18), 0.03, rng)
	_tile_base(img, 7, Color(0.47, 0.46, 0.45), 0.05, rng)
	_tile_base(img, 8, Color(0.5, 0.45, 0.27), 0.04, rng)
	_tile_base(img, 9, Color(0.24, 0.45, 0.15), 0.04, rng)
	# grass blades
	for i in [0, 1, 2]:
		for k in 10:
			var x := rng.randi_range(1, TILE - 3)
			var y := rng.randi_range(1, TILE - 4)
			var c := Color(0.52, 0.74, 0.26) if k % 2 == 0 else Color(0.26, 0.45, 0.13)
			_blend(img, i * TILE + x, y, c)
			_blend(img, i * TILE + x, y + 1, c)
	for k in 3:
		var fx := rng.randi_range(3, TILE - 4)
		var fy := rng.randi_range(3, TILE - 4)
		var fc := Color(0.98, 0.95, 0.7) if k % 2 == 0 else Color(1.0, 0.85, 0.25)
		rect(img, 2 * TILE + fx, fy, 2, 2, fc)
	for k in 7:
		var px := rng.randi_range(1, TILE - 4)
		var py := rng.randi_range(1, TILE - 4)
		rect(img, 3 * TILE + px, py, 2, 2, Color(0.45, 0.36, 0.2) if k % 2 == 0 else Color(0.74, 0.63, 0.42))
	for wi in [4, 5]:
		for k in 6:
			var wx := rng.randi_range(0, TILE - 9)
			var wy := rng.randi_range(1, TILE - 2)
			rect(img, wi * TILE + wx, wy, rng.randi_range(5, 9), 1, Color(0.5, 0.75, 0.95, 0.65))
	for py2 in [0, 8, 16, 24]:
		rect(img, 6 * TILE, py2, TILE, 1, Color(0.22, 0.13, 0.06))
		rect(img, 6 * TILE, py2 + 1, TILE, 1, Color(0.62, 0.45, 0.25))
	for k in 5:
		var cx := rng.randi_range(2, TILE - 8)
		var cy := rng.randi_range(2, TILE - 3)
		rect(img, 7 * TILE + cx, cy, rng.randi_range(4, 7), 1, Color(0.28, 0.27, 0.27))
	for k in 8:
		var sx := rng.randi_range(1, TILE - 3)
		var sy := rng.randi_range(1, TILE - 3)
		rect(img, 8 * TILE + sx, sy, 2, 1, Color(0.3, 0.26, 0.14))
	return img


# ---------------------------------------------------------------- objects
## foot point of tree textures: (20, 54)
static func make_tree(variant: int) -> Image:
	var img := _new(40, 60)
	ellipse(img, 20, 54, 13, 5, Color(0, 0, 0, 0.28))
	rect(img, 18, 44, 4, 10, Color(0.34, 0.21, 0.1))
	if variant == 1:
		var l := Color(0.34, 0.64, 0.2)
		ellipse(img, 20, 30, 15, 16, l.darkened(0.35))
		ellipse(img, 17, 27, 12, 13, l)
		ellipse(img, 14, 22, 6, 6, l.lightened(0.18))
	else:
		var l2 := Color(0.2, 0.52, 0.2) if variant == 0 else Color(0.16, 0.46, 0.26)
		var d2 := l2.darkened(0.35)
		tri(img, 20, 26, 49, 17, l2, d2)
		tri(img, 20, 14, 38, 14, l2.lightened(0.08), d2)
		tri(img, 20, 2, 27, 10, l2.lightened(0.16), d2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 100 + variant
	speckle(img, rng, 0.14, 0.14)
	return img


## foot point of peak textures: (40, 64)
static func make_peak(variant: int) -> Image:
	var img := _new(80, 70)
	ellipse(img, 40, 64, 31, 6, Color(0, 0, 0, 0.3))
	var light := Color(0.64, 0.62, 0.6)
	var dark := Color(0.4, 0.39, 0.38)
	tri(img, 40, 6, 64, 32, light, dark)
	tri(img, 22 + variant * 4, 24, 64, 20, light.lightened(0.05), dark)
	tri(img, 60 - variant * 3, 28, 64, 17, light, dark.darkened(0.1))
	tri(img, 40, 6, 20, 7, Color(0.95, 0.95, 0.98), Color(0.8, 0.82, 0.88))
	var rng := RandomNumberGenerator.new()
	rng.seed = 200 + variant
	speckle(img, rng, 0.2, 0.18)
	return img


## foot point of gold/stone textures: (22, 28)
static func make_ore(gold: bool) -> Image:
	var img := _new(44, 34)
	ellipse(img, 22, 28, 18, 5, Color(0, 0, 0, 0.3))
	var base := Color(0.5, 0.45, 0.38) if gold else Color(0.58, 0.58, 0.6)
	ellipse(img, 22, 21, 17, 9, base.darkened(0.3))
	ellipse(img, 17, 18, 11, 8, base)
	ellipse(img, 28, 19, 8, 6, base.lightened(0.08))
	if gold:
		var g := Color(1.0, 0.82, 0.15)
		for p in [Vector2(15, 15), Vector2(22, 19), Vector2(29, 16), Vector2(19, 11), Vector2(25, 12), Vector2(12, 20)]:
			ellipse(img, p.x, p.y, 3.0, 2.4, g)
			ellipse(img, p.x - 1, p.y - 1, 1.2, 1.0, Color(1, 0.97, 0.7))
	else:
		for p2 in [Vector2(16, 14), Vector2(26, 13), Vector2(21, 18)]:
			ellipse(img, p2.x, p2.y, 4.0, 3.0, base.lightened(0.2))
	var rng := RandomNumberGenerator.new()
	rng.seed = 300 if gold else 301
	speckle(img, rng, 0.12, 0.1)
	return img


# ---------------------------------------------------------------- units
static func unit_foot(kind: String) -> Vector2:
	match kind:
		"spearman":
			return Vector2(12, 34)
		"archer":
			return Vector2(12, 31)
		"cavalry":
			return Vector2(22, 34)
	return Vector2(12, 28)


static func make_unit(kind: String, col: Color) -> Image:
	var skin := Color(0.88, 0.68, 0.5)
	var dark := col.darkened(0.35)
	var leg := Color(0.3, 0.2, 0.14)
	var steel := Color(0.78, 0.8, 0.84)
	var wood := Color(0.45, 0.3, 0.15)
	var img: Image
	if kind == "cavalry":
		img = _new(44, 38)
		ellipse(img, 22, 34, 17, 4, Color(0, 0, 0, 0.3))
		var horse := Color(0.5, 0.31, 0.16)
		rect(img, 10, 26, 3, 8, horse.darkened(0.3))
		rect(img, 16, 27, 3, 7, horse.darkened(0.3))
		rect(img, 27, 27, 3, 7, horse.darkened(0.3))
		rect(img, 32, 26, 3, 8, horse.darkened(0.3))
		ellipse(img, 22, 24, 15, 7, horse)
		ellipse(img, 33, 17, 4, 8, horse)
		ellipse(img, 38, 12, 5, 3.5, horse.lightened(0.05))
		rect(img, 6, 21, 3, 8, horse.darkened(0.2))
		rect(img, 18, 12, 9, 12, col)
		rect(img, 18, 12, 4, 12, dark)
		ellipse(img, 22, 8, 4.5, 4.5, skin)
		ellipse(img, 22, 5.5, 5, 3, steel.darkened(0.15))
		rect(img, 30, 0, 2, 22, wood)
		rect(img, 29, 0, 4, 4, steel)
	else:
		var h := 38 if kind == "spearman" else 34
		img = _new(24, h)
		var fy := 34.0 if kind == "spearman" else (31.0 if kind == "archer" else 28.0)
		ellipse(img, 12, fy, 8, 3, Color(0, 0, 0, 0.3))
		var ly := int(fy) - 9
		rect(img, 8, ly, 3, 8, leg)
		rect(img, 13, ly, 3, 8, leg)
		rect(img, 7, ly - 10, 10, 11, col)
		rect(img, 7, ly - 10, 4, 11, dark)
		rect(img, 7, ly - 2, 10, 2, Color(0.35, 0.25, 0.1))
		ellipse(img, 12, ly - 14, 4.5, 4.5, skin)
		match kind:
			"worker":
				ellipse(img, 12, ly - 17, 8, 2.6, Color(0.86, 0.74, 0.4))
				ellipse(img, 12, ly - 18, 4.5, 3, Color(0.76, 0.64, 0.32))
				rect(img, 18, ly - 12, 2, 14, wood)
				rect(img, 16, ly - 13, 6, 2, Color(0.6, 0.6, 0.62))
			"spearman":
				ellipse(img, 12, ly - 17, 5, 3.2, steel.darkened(0.2))
				rect(img, 19, 2, 2, 32, wood)
				rect(img, 18, 0, 4, 4, steel)
				ellipse(img, 6, ly - 4, 4, 6, dark)
				ellipse(img, 6, ly - 4, 2.2, 3.5, Color(0.9, 0.75, 0.3))
			"archer":
				ellipse(img, 12, ly - 17, 5, 3, dark)
				for i in range(-9, 10):
					var bx := 19 + int(-float(i * i) / 24.0) + 3
					_blend(img, bx, ly - 6 + i, wood)
				rect(img, 20, ly - 15, 1, 19, Color(0.9, 0.9, 0.85))
	return img


static func trap(img: Image, cx: float, top: float, bottom: float, top_hw: float, bottom_hw: float, light: Color, dark: Color) -> void:
	var span := maxf(1.0, bottom - top)
	for y in range(int(top), int(bottom) + 1):
		var k := (float(y) - top) / span
		var hw := lerpf(top_hw, bottom_hw, k)
		for x in range(int(cx - hw), int(cx + hw) + 1):
			_blend(img, x, y, light if float(x) < cx else dark)


## Royal Palace (4x4 tiles footprint). foot = bottom-centre of the footprint.
static func palace_foot() -> Vector2:
	return Vector2(72, 128)


static func make_palace(col: Color) -> Image:
	var img := _new(144, 150)
	var gold := Color(0.95, 0.76, 0.25)
	var stone := Color(0.62, 0.6, 0.57)
	var wood := Color(0.35, 0.22, 0.1)
	ellipse(img, 72, 128, 66, 10, Color(0, 0, 0, 0.3))
	rect(img, 10, 106, 124, 22, stone.darkened(0.25))
	rect(img, 10, 106, 124, 4, stone.lightened(0.12))
	rect(img, 20, 94, 104, 14, stone)
	rect(img, 20, 94, 104, 3, stone.lightened(0.15))
	for i in 5:
		rect(img, 56 - i * 2, 108 + i * 4, 32 + i * 4, 4, stone.lightened(0.08 + 0.04 * i))
	rect(img, 30, 58, 84, 38, col.darkened(0.15))
	rect(img, 30, 58, 84, 4, gold)
	rect(img, 30, 92, 84, 3, gold)
	for px in [34, 52, 88, 104]:
		rect(img, px, 62, 6, 30, gold.darkened(0.2))
	rect(img, 62, 72, 20, 22, Color(0.15, 0.05, 0.04))
	ellipse(img, 72, 72, 10, 6, Color(0.15, 0.05, 0.04))
	trap(img, 72, 44, 60, 30, 52, col, col.darkened(0.3))
	rect(img, 20, 59, 104, 2, gold)
	trap(img, 72, 30, 44, 20, 38, col.lightened(0.05), col.darkened(0.3))
	rect(img, 34, 43, 76, 2, gold)
	trap(img, 72, 17, 30, 10, 26, col.lightened(0.1), col.darkened(0.3))
	rect(img, 46, 29, 52, 2, gold)
	rect(img, 71, 3, 2, 15, gold)
	ellipse(img, 72, 4, 3, 3, gold)
	rect(img, 118, 40, 2, 54, wood)
	rect(img, 120, 40, 14, 9, col)
	var rng := RandomNumberGenerator.new()
	rng.seed = 400
	speckle(img, rng, 0.1, 0.1)
	return img


static func make_flag_icon(col: Color) -> Image:
	var img := _new(24, 32)
	rect(img, 5, 3, 2, 26, Color(0.45, 0.3, 0.15))
	rect(img, 7, 4, 14, 10, col)
	rect(img, 7, 4, 14, 2, col.lightened(0.25))
	ellipse(img, 6, 29, 5, 2, Color(0, 0, 0, 0.3))
	return img
