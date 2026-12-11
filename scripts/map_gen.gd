class_name MapGen
extends RefCounted
## Procedural 192x192 "Green Valley" 1v1 map.
## The map is point-symmetric (rotated 180 degrees) so both players get the same layout.
## Stronghold-style layout: each keep sits in a cleared courtyard framed by rocky outcrops,
## forests and a river moat with bridges. Gold mine SITES are marked (terrain GOLD + gold_sites)
## but contain no building - the Gold Mine building is placed on them in the next milestone.

const N := 192

const GRASS := 0
const DIRT := 1
const WATER := 2
const BRIDGE := 3
const ROCK := 4
const SHORE := 5
const FLOOR := 6
const FARM := 7
const SWAMP := 8
const GOLD := 9      # gold mine site ground (passable, reserved for a Gold Mine building)
const BRIDGE_Y := 10 # bridge whose planks run along the grid Y axis (BRIDGE runs along X)

const O_NONE := 0
const O_TREE := 1
const O_PEAK := 4

const D_NONE := 0
const D_FLOWERS := 1
const D_NUGGET := 2
# HD props (v0.3) - all passable, purely visual
const D_BERRY := 3
const D_BLOOM := 4
const D_TWIG := 5
const D_TUFT := 6
const D_MUSH := 7
const D_HAY := 8
const D_SCARE := 9
const D_STUMP := 10
const D_LOG := 11
const D_PILLAR := 12
const D_SKULL := 13
const D_CART := 14
const D_WAGON := 15
const D_CARTB := 16
const D_TORCH := 17
const D_BUSHT := 18
const D_FENCE := 19

# River A (north-east side). River B is River A rotated 180 degrees.
const RIVER_A := [
	Vector2(30, -4), Vector2(48, 26), Vector2(78, 48), Vector2(115, 60),
	Vector2(150, 85), Vector2(172, 112), Vector2(196, 130),
]
# x, y, radius (each is mirrored automatically)
const MOUNTAINS := [
	Vector3(96, 96, 6.5), Vector3(58, 98, 4.5), Vector3(112, 38, 4.0),
	Vector3(12, 40, 5.5), Vector3(80, 22, 4.5),
]

# Rocky outcrops framing each keep: x, y offset from the player-0 start, radius (mirrored for player 1).
const OUTCROPS := [
	Vector3(-20, -20, 4.2), Vector3(24, -34, 4.0), Vector3(-6, 22, 3.4), Vector3(30, 18, 3.2),
]
# Gold mine sites per player (offset from the player-0 start, mirrored for player 1) + neutral sites.
const GOLD_OFFS := [Vector2i(-12, -14), Vector2i(20, -22), Vector2i(-18, -34)]
const NEUTRAL_GOLD := [Vector2i(96, 70)]
# Farm fields beside each keep: x, y offset, radius x, radius y.
const BASE_FARMS := [Vector4(14, 6, 6, 4), Vector4(24, 10, 5, 4)]

var terrain := PackedByteArray()
var decor := PackedByteArray()
var gold_sites: Array[Vector3i] = []  # x, y, owner (0 / 1 = start area, -1 = neutral)
var objects := PackedByteArray()
var protect := PackedByteArray()
var starts: Array[Vector2i] = []
var bridges: Array = []  # each: [center: Vector2, dir: Vector2]
var _seed := 1


static func hash2(x: int, y: int, salt: int) -> float:
	var n: int = x * 374761393 + y * 668265263 + salt * 1442695041
	n = (n ^ (n >> 13)) * 1274126177
	n = n ^ (n >> 16)
	return float(n & 0xFFFF) / 65535.0


static func rot(p: Vector2) -> Vector2:
	return Vector2(N, N) - p


static func is_bridge(t: int) -> bool:
	return t == BRIDGE or t == BRIDGE_Y


func is_solid(x: int, y: int) -> bool:
	var i := y * N + x
	var t := terrain[i]
	return t == WATER or t == ROCK or objects[i] != O_NONE


func generate(seed_value: int) -> void:
	_seed = seed_value
	terrain.resize(N * N)
	terrain.fill(GRASS)
	objects.resize(N * N)
	objects.fill(O_NONE)
	protect.resize(N * N)
	protect.fill(0)
	decor.resize(N * N)
	decor.fill(D_NONE)
	gold_sites.clear()
	bridges.clear()
	starts.clear()
	starts.append(Vector2i(34, 158))
	starts.append(Vector2i(N - 1 - 34, N - 1 - 158))

	var wob := FastNoiseLite.new()
	wob.seed = seed_value
	wob.frequency = 0.03
	var detail := FastNoiseLite.new()
	detail.seed = seed_value + 1
	detail.frequency = 0.12
	var forest := FastNoiseLite.new()
	forest.seed = seed_value + 2
	forest.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	forest.frequency = 0.06
	forest.fractal_type = FastNoiseLite.FRACTAL_FBM
	forest.fractal_octaves = 3

	_build_rivers(wob)
	_build_mountains(detail)
	_build_outcrops(detail)
	_build_paths(wob)
	_build_edges(detail)
	_build_gold_sites()
	_build_forest(forest, detail)
	_build_shores()
	_build_farmland(detail)
	_build_swamps(detail)
	_build_decor()
	_build_scatter()
	_build_props()


# ------------------------------------------------------------ helpers
func _in(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < N and y < N


func _sample_polyline(poly: Array, step: float) -> Array:
	var out: Array = []
	var total := 0.0
	for i in range(poly.size() - 1):
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[i + 1]
		var seg := b - a
		var seg_len := seg.length()
		var dir := seg / seg_len
		var t := 0.0
		while t < seg_len:
			out.append([a + dir * t, dir, total + t])
			t += step
		total += seg_len
	return out


func _stamp_disc(c: Vector2, r: float, t: int) -> void:
	for y in range(int(floor(c.y - r)), int(ceil(c.y + r)) + 1):
		for x in range(int(floor(c.x - r)), int(ceil(c.x + r)) + 1):
			if not _in(x, y):
				continue
			if Vector2(x + 0.5, y + 0.5).distance_to(c) <= r:
				terrain[y * N + x] = t


# ------------------------------------------------------------ rivers + bridges
func _build_rivers(wob: FastNoiseLite) -> void:
	var pts: Array = []
	for s in _sample_polyline(RIVER_A, 0.6):
		var dir: Vector2 = s[1]
		var l: float = s[2]
		var nrm := Vector2(-dir.y, dir.x)
		var c: Vector2 = s[0] + nrm * wob.get_noise_1d(l) * 9.0
		var hw := 2.5 + wob.get_noise_1d(l * 0.7 + 1000.0) * 1.1
		pts.append([c, dir, hw])
	for p in pts:
		_stamp_disc(p[0], p[2], WATER)
		_stamp_disc(rot(p[0]), p[2], WATER)
	for f in [0.2, 0.5, 0.8]:
		var p2: Array = pts[int(pts.size() * f)]
		_make_bridge(p2[0], p2[1])
		_make_bridge(rot(p2[0]), -p2[1])


func _make_bridge(c: Vector2, dir: Vector2) -> void:
	bridges.append([c, dir])
	var nrm := Vector2(-dir.y, dir.x)
	# Travel across the river runs along nrm: pick the grid axis it is closest to.
	var axis := BRIDGE if absf(nrm.x) >= absf(nrm.y) else BRIDGE_Y
	for y in range(int(c.y) - 12, int(c.y) + 13):
		for x in range(int(c.x) - 12, int(c.x) + 13):
			if not _in(x, y):
				continue
			var v := Vector2(x + 0.5, y + 0.5) - c
			var lat := absf(v.dot(dir))
			var across := absf(v.dot(nrm))
			var i := y * N + x
			if lat <= 1.8 and across <= 7.0:
				if terrain[i] == WATER:
					terrain[i] = axis
				elif terrain[i] != ROCK and not is_bridge(terrain[i]):
					terrain[i] = DIRT
			if lat <= 4.5 and across <= 10.0:
				protect[i] = 1


# ------------------------------------------------------------ mountains
func _build_mountains(detail: FastNoiseLite) -> void:
	for m in MOUNTAINS:
		_mountain(Vector2(m.x, m.y), m.z, detail)
		_mountain(rot(Vector2(m.x, m.y)), m.z, detail)


func _mountain(c: Vector2, r: float, detail: FastNoiseLite, inner: float = 0.75, cut: float = 0.3) -> void:
	for y in range(int(c.y - r) - 3, int(c.y + r) + 4):
		for x in range(int(c.x - r) - 3, int(c.x + r) + 4):
			if not _in(x, y):
				continue
			var i := y * N + x
			if terrain[i] == WATER or is_bridge(terrain[i]):
				continue
			var d := Vector2(x + 0.5, y + 0.5).distance_to(c)
			var rr := r * (0.85 + 0.5 * detail.get_noise_2d(x * 1.7, y * 1.7))
			if d <= rr:
				terrain[i] = ROCK
				objects[i] = O_NONE
				protect[i] = 1
				if d <= rr * inner and (x + y) % 2 == 0 and hash2(x, y, 21) > cut:
					objects[i] = O_PEAK


# ------------------------------------------------------------ dirt paths + base plazas
func _build_paths(wob: FastNoiseLite) -> void:
	var s0 := Vector2(starts[0]) + Vector2(0.5, 0.5)
	var s1 := Vector2(starts[1]) + Vector2(0.5, 0.5)
	# bridge centres in the middle of each river (index 1 and 4 -> f=0.5)
	var bridge_a: Vector2 = bridges[2][0]  # f = 0.5 of river A
	var bridge_b: Vector2 = bridges[3][0]  # rotated copy
	# two roads go around the central mountain (east and west side)
	_stamp_path([s0, bridge_b], wob)
	_stamp_path([bridge_a, s1], wob)
	_stamp_path([bridge_b, Vector2(112, 100), bridge_a], wob)
	_stamp_path([bridge_b, Vector2(80, 92), bridge_a], wob)
	for s in [s0, s1]:
		_plaza(s, 7.0, wob)


func _stamp_path(poly: Array, wob: FastNoiseLite) -> void:
	for s in _sample_polyline(poly, 0.8):
		var dir: Vector2 = s[1]
		var l: float = s[2]
		var nrm := Vector2(-dir.y, dir.x)
		var c: Vector2 = s[0] + nrm * sin(l * 0.07) * 2.0
		var r := 1.2 + wob.get_noise_1d(l * 3.0) * 0.5
		for y in range(int(c.y - 4), int(c.y + 5)):
			for x in range(int(c.x - 4), int(c.x + 5)):
				if not _in(x, y):
					continue
				var d := Vector2(x + 0.5, y + 0.5).distance_to(c)
				var i := y * N + x
				if d <= r and (terrain[i] == GRASS):
					terrain[i] = DIRT
				if d <= 3.8:
					protect[i] = 1


func _plaza(c: Vector2, r: float, wob: FastNoiseLite) -> void:
	for y in range(int(c.y - r) - 3, int(c.y + r) + 4):
		for x in range(int(c.x - r) - 3, int(c.x + r) + 4):
			if not _in(x, y):
				continue
			var d := Vector2(x + 0.5, y + 0.5).distance_to(c)
			var rr := r * (0.85 + 0.35 * wob.get_noise_2d(x * 4.0, y * 4.0))
			var i := y * N + x
			if d <= rr and terrain[i] == GRASS:
				terrain[i] = DIRT
			if d <= r + 3.0:
				protect[i] = 1


# ------------------------------------------------------------ map edges (cliffs + dense forest)
func _build_edges(detail: FastNoiseLite) -> void:
	for y in N:
		for x in N:
			var i := y * N + x
			if terrain[i] == WATER or is_bridge(terrain[i]):
				continue
			var e := mini(mini(x, y), mini(N - 1 - x, N - 1 - y))
			var n := detail.get_noise_2d(x, y)
			if float(e) < 2.5 + n * 3.0:
				terrain[i] = ROCK
				objects[i] = O_NONE
				if e >= 1 and x % 2 == 0 and hash2(x, y, 31) > 0.35:
					objects[i] = O_PEAK


# ------------------------------------------------------------ forests
func _build_forest(forest: FastNoiseLite, detail: FastNoiseLite) -> void:
	var c0 := Vector2(starts[0]) + Vector2(0.5, 0.5)
	var c1 := Vector2(starts[1]) + Vector2(0.5, 0.5)
	for y in N:
		for x in N:
			var i := y * N + x
			var t := terrain[i]
			if t == WATER or is_bridge(t) or t == ROCK or t == GOLD:
				continue
			if protect[i] == 1 or objects[i] != O_NONE:
				continue
			var c := Vector2(x + 0.5, y + 0.5)
			var ds := minf(c.distance_to(c0), c.distance_to(c1))
			if ds < 13.0:
				continue
			var e := mini(mini(x, y), mini(N - 1 - x, N - 1 - y))
			var n := (forest.get_noise_2d(x, y) + forest.get_noise_2d(N - 1 - x, N - 1 - y)) * 0.5
			if ds > 14.0 and ds < 28.0:
				n += 0.2 * (1.0 - absf(ds - 21.0) / 7.0)
			var edge := float(e) < 9.0 + detail.get_noise_2d(x, y) * 4.0
			if edge or n > 0.2:
				var chance := 0.9 if edge else 0.78
				if hash2(x, y, 11) < chance:
					objects[i] = O_TREE
					if t == GRASS:
						terrain[i] = FLOOR


func _build_shores() -> void:
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for y in N:
		for x in N:
			var i := y * N + x
			var t := terrain[i]
			if t != GRASS and t != DIRT and t != FLOOR:
				continue
			for d in dirs:
				var nx: int = x + d.x
				var ny: int = y + d.y
				if _in(nx, ny) and terrain[ny * N + nx] == WATER:
					terrain[i] = SHORE
					break


# ------------------------------------------------------------ cultivated fields
func _build_farmland(detail: FastNoiseLite) -> void:
	# Each field: [center, radius x, radius y]
	var fields: Array = []
	var a := Vector2(52, 44)
	var b := Vector2(112, 54)
	for c in [a, rot(a), b, rot(b)]:
		fields.append([c, 7.0, 5.0])
	# Farm fields beside each keep (Stronghold-style home farmland).
	var c0 := Vector2(starts[0]) + Vector2(0.5, 0.5)
	for f in BASE_FARMS:
		var fc := c0 + Vector2(f.x, f.y)
		fields.append([fc, f.z, f.w])
		fields.append([rot(fc), f.z, f.w])
	for field in fields:
		var c: Vector2 = field[0]
		var rx: float = field[1]
		var ry: float = field[2]
		for y in range(int(c.y - ry) - 1, int(c.y + ry) + 2):
			for x in range(int(c.x - rx) - 1, int(c.x + rx) + 2):
				if not _in(x, y):
					continue
				var i := y * N + x
				if terrain[i] == WATER or is_bridge(terrain[i]) or terrain[i] == ROCK or terrain[i] == GOLD or objects[i] != O_NONE or protect[i] == 1:
					continue
				var dx: float = (float(x) - c.x) / rx
				var dy: float = (float(y) - c.y) / ry
				if dx * dx + dy * dy < 1.0 + detail.get_noise_2d(x * 0.7, y * 0.7) * 0.12:
					terrain[i] = FARM
					protect[i] = 1


# ------------------------------------------------------------ wetland patches
func _build_swamps(detail: FastNoiseLite) -> void:
	for y in N:
		for x in N:
			var mirror_x := N - 1 - x
			var mirror_y := N - 1 - y
			var i := y * N + x
			var mi := mirror_y * N + mirror_x
			if i > mi or terrain[i] != GRASS or terrain[mi] != GRASS:
				continue
			if objects[i] != O_NONE or objects[mi] != O_NONE or protect[i] == 1 or protect[mi] == 1:
				continue
			var near_water := false
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx: int = x + d.x
				var ny: int = y + d.y
				if _in(nx, ny) and (terrain[ny * N + nx] == WATER or terrain[ny * N + nx] == SHORE):
					near_water = true
					break
			var noise_value := (detail.get_noise_2d(x * 0.35, y * 0.35) + detail.get_noise_2d(mirror_x * 0.35, mirror_y * 0.35)) * 0.5
			var chance := (hash2(x, y, 83) + hash2(mirror_x, mirror_y, 83)) * 0.5
			if near_water and noise_value > 0.18 and chance > 0.25:
				terrain[i] = SWAMP
				terrain[mi] = SWAMP


# ------------------------------------------------------------ outcrops framing each keep
func _build_outcrops(detail: FastNoiseLite) -> void:
	var c0 := Vector2(starts[0]) + Vector2(0.5, 0.5)
	for o in OUTCROPS:
		var c := c0 + Vector2(o.x, o.y)
		_mountain(c, o.z, detail, 0.8, 0.25)
		_mountain(rot(c), o.z, detail, 0.8, 0.25)


# ------------------------------------------------------------ gold mine sites
func _build_gold_sites() -> void:
	for off in GOLD_OFFS:
		var cell: Vector2i = starts[0] + off
		_add_gold_site(cell, 0)
		_add_gold_site(Vector2i(N - 1 - cell.x, N - 1 - cell.y), 1)
	for cell in NEUTRAL_GOLD:
		_add_gold_site(cell, -1)
		_add_gold_site(Vector2i(N - 1 - cell.x, N - 1 - cell.y), -1)


func _add_gold_site(c: Vector2i, owner_team: int) -> void:
	gold_sites.append(Vector3i(c.x, c.y, owner_team))
	# 3x3 gold ground (future Gold Mine footprint) inside a 7x7 protected, cleared area.
	for y in range(c.y - 3, c.y + 4):
		for x in range(c.x - 3, c.x + 4):
			if not _in(x, y):
				continue
			var i := y * N + x
			if terrain[i] == WATER or is_bridge(terrain[i]):
				continue
			protect[i] = 1
			objects[i] = O_NONE
			if absi(x - c.x) <= 1 and absi(y - c.y) <= 1:
				terrain[i] = GOLD
			elif terrain[i] == ROCK:
				terrain[i] = DIRT
	# Small gold nugget decals so the site reads at a glance.
	for d in [Vector2i(-1, -1), Vector2i(1, 0), Vector2i(0, 1)]:
		decor[(c.y + d.y) * N + c.x + d.x] = D_NUGGET


# ------------------------------------------------------------ flower decals (passable, mirrored)
func _build_decor() -> void:
	for y in N:
		for x in N:
			var mirror_x := N - 1 - x
			var mirror_y := N - 1 - y
			var i := y * N + x
			var mi := mirror_y * N + mirror_x
			if i > mi or terrain[i] != GRASS or terrain[mi] != GRASS:
				continue
			if objects[i] != O_NONE or objects[mi] != O_NONE or decor[i] != D_NONE or decor[mi] != D_NONE:
				continue
			if hash2(x, y, 57) < 0.012:
				decor[i] = D_FLOWERS
				decor[mi] = D_FLOWERS


# ------------------------------------------------------------ HD scatter (bushes, farm props, forest litter)
func _build_scatter() -> void:
	for y in N:
		for x in N:
			var mirror_x := N - 1 - x
			var mirror_y := N - 1 - y
			var i := y * N + x
			var mi := mirror_y * N + mirror_x
			if i >= mi or decor[i] != D_NONE or decor[mi] != D_NONE:
				continue
			if objects[i] != O_NONE or objects[mi] != O_NONE or protect[i] == 1 or protect[mi] == 1:
				continue
			var t := terrain[i]
			if t != terrain[mi]:
				continue
			var r := hash2(x, y, 91)
			var kind := D_NONE
			if t == GRASS:
				if r < 0.004:
					kind = D_BERRY
				elif r < 0.008:
					kind = D_BLOOM
				elif r < 0.012:
					kind = D_TWIG
				elif r < 0.026:
					kind = D_TUFT
				elif r < 0.029:
					kind = D_MUSH
				elif r < 0.0325:
					kind = D_BUSHT
				elif r < 0.0334:
					kind = D_PILLAR
				elif r < 0.0344:
					kind = D_SKULL
			elif t == FARM:
				if r < 0.02:
					kind = D_HAY
				elif r < 0.03:
					kind = D_SCARE
			elif t == FLOOR:
				if r < 0.03:
					kind = D_STUMP
				elif r < 0.05:
					kind = D_LOG
				elif r < 0.07:
					kind = D_MUSH
			if kind != D_NONE:
				decor[i] = kind
				decor[mi] = kind


# Carts, wagons and torches around both keeps (mirrored for player 1).
func _build_props() -> void:
	var offs := [
		[Vector2i(-6, 3), D_CART], [Vector2i(5, -6), D_WAGON], [Vector2i(-4, -7), D_CARTB],
		[Vector2i(7, 4), D_TORCH], [Vector2i(-7, -1), D_TORCH], [Vector2i(3, 6), D_HAY],
	]
	for o in offs:
		var c: Vector2i = starts[0] + o[0]
		for cell in [c, Vector2i(N - 1 - c.x, N - 1 - c.y)]:
			if not _in(cell.x, cell.y):
				continue
			var i: int = cell.y * N + cell.x
			if terrain[i] == WATER or terrain[i] == ROCK or is_bridge(terrain[i]) or objects[i] != O_NONE:
				continue
			decor[i] = o[1]


# ------------------------------------------------------------ minimap
func make_minimap() -> Image:
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	var cols := {
		GRASS: Color(0.38, 0.6, 0.2),
		DIRT: Color(0.62, 0.5, 0.3),
		WATER: Color(0.13, 0.4, 0.75),
		BRIDGE: Color(0.5, 0.34, 0.18),
		BRIDGE_Y: Color(0.5, 0.34, 0.18),
		GOLD: Color(0.9, 0.75, 0.15),
		ROCK: Color(0.5, 0.5, 0.5),
		SHORE: Color(0.5, 0.45, 0.27),
		FLOOR: Color(0.24, 0.45, 0.15),
		FARM: Color(0.36, 0.25, 0.13),
		SWAMP: Color(0.27, 0.35, 0.22),
	}
	for y in N:
		for x in N:
			var i := y * N + x
			var c: Color = cols[terrain[i]]
			match objects[i]:
				O_TREE:
					c = Color(0.1, 0.3, 0.1)
				O_PEAK:
					c = Color(0.62, 0.62, 0.62)
			img.set_pixel(x, y, c)
	return img
