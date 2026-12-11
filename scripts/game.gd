extends Node2D
## Game scene: builds the 192x192 map, camera, units, touch controls and HUD.
##
## Touch controls
##   1 finger drag ........ pan camera
##   tap own unit ......... select (double tap = select all of same type on screen)
##   tap ground ........... move selected units
##   long-press + drag .... box select
##   2 fingers ............ pinch zoom (+ pan)
## Desktop test: mouse drag = pan, wheel = zoom, right click = move, WASD/arrows = pan.

const ISO_TILE_W := 64.0
const ISO_TILE_H := 32.0
const N := MapGen.N
const MIN_ZOOM := 0.5
const MAX_ZOOM := 2.5
const LONG_PRESS_MS := 350

enum Mode { NONE, PENDING, PAN, BOX_READY, BOX, PINCH, IGNORE }

var gen: MapGen
var ground: Node2D
var chunk_root: Node2D
var unit_root: Node2D
var cam: Camera2D
var hud: Hud
var astar: AStarGrid2D
var units: Array[Unit] = []
var selected: Array[Unit] = []
var buildings: Array[Building] = []
var selected_building: Building = null
var building_root: Node2D
var economy: EconomyManager
var pop_cap := 50
var _rally_mode := false

var _touches := {}
var _ui_touches := {}
var _mode: int = Mode.NONE
var _press_pos := Vector2.ZERO
var _press_t := 0
var _pinch_prev := 0.0
var _pinch_mid := Vector2.ZERO
var _has_pinch_mid := false
var _last_tap_unit: Unit = null
var _last_tap_t := 0
var _unit_tex := {}
var _ready_done := false

const DAY_LENGTH := 300.0  # real seconds (at 1x) for one 24h in-game day
var game_time := 0.0
var session_elapsed := 0.0
var groups: Array = [[], [], [], [], [], []]
var canvas_mod: CanvasModulate
var _hud_acc := 0.0


func _ready() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	economy = EconomyManager.new()
	economy.initialize()
	economy.gold_changed.connect(_on_gold_changed)
	hud = Hud.new()
	add_child(hud)
	hud.deselect_requested.connect(func(): _select([]))
	hud.stop_requested.connect(_stop_selected)
	hud.select_all_requested.connect(select_all_own)
	hud.quit_requested.connect(_quit_to_menu)
	hud.jump_requested.connect(_jump_to)
	hud.group_select.connect(_group_select)
	hud.group_assign.connect(_group_assign)
	hud.train_requested.connect(_on_train)
	hud.rally_requested.connect(_on_rally)
	hud.save_requested.connect(save_game)
	hud.show_loading(true)
	await get_tree().process_frame
	await get_tree().process_frame
	await _build_world()
	hud.show_loading(false)
	_ready_done = true


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and _ready_done:
		hud.open_pause_menu()


# ================================================================== world build
func _build_world() -> void:
	canvas_mod = CanvasModulate.new()
	add_child(canvas_mod)
	gen = MapGen.new()
	gen.generate(Settings.map_seed)
	await _build_tiles()
	_build_objects()
	building_root = Node2D.new()
	add_child(building_root)
	_setup_astar()
	_spawn_palaces()
	unit_root = Node2D.new()
	add_child(unit_root)
	_setup_camera()
	_spawn_start_units()
	hud.setup(self, ImageTexture.create_from_image(gen.make_minimap()))
	hud.set_gold(economy.get_gold(0))
	var test := astar.get_id_path(gen.starts[0], gen.starts[1])
	print("Start areas connected: ", not test.is_empty())
	if test.is_empty():
		hud.toast(Settings.t("no_path"))


## ------------------------------------------------------------------
## HD terrain (v0.3): seamless ground textures are mapped in GRID space (so they are
## projected into the isometric view like real ground), neighbouring ground types are
## softly blended with vertex-alpha overlays, and water gets a smooth shallow->deep gradient.
## ------------------------------------------------------------------
const HD := "res://assets/hd/"
const TEX_CELLS := 8.0          # how many grid cells one 512 px ground texture spans
const BLEND_MID := 0.22         # alpha at the middle of a blend quad (edge = 1, far side = 0)

const GT_GRASS := 0
const GT_DRY := 1
const GT_FOREST := 2
const GT_DIRT := 3
const GT_SAND := 4
const GT_ROCK := 5
const GT_SWAMP := 6
const GT_FARM := 7
const GT_WATER := 8
const GT_GOLD := 9
const GT_BRIDGE := 10
# texture file (assets/hd/tex/<name>.png) for every ground type
const GT_TEX := ["grass", "grass_dry", "forest", "dirt", "sand", "rock", "swamp", "farm", "water_shallow", "dirt", "water_shallow"]
# higher priority spreads softly onto lower priority; -1 = crisp edge (fields, gold, bridges)
const GT_PRIO := [3, 4, 5, 7, 9, 8, 2, -1, 1, -1, -1]
const GT_UV_CELLS := [8.0, 8.0, 8.0, 8.0, 8.0, 8.0, 8.0, 5.0, 8.0, 8.0, 8.0]
const GT_TINT := {GT_GOLD: Color(1.28, 1.02, 0.55)}

var _hd_cache: Dictionary = {}


## Loads a PNG and gives it mipmaps so it stays smooth when zoomed out.
func _hd(path: String) -> Texture2D:
	if _hd_cache.has(path):
		return _hd_cache[path]
	var t := load(path) as Texture2D
	var out: Texture2D = t
	if t != null:
		var img := t.get_image()
		if img != null:
			if img.is_compressed():
				img.decompress()
			if not img.has_mipmaps():
				img.generate_mipmaps()
			out = ImageTexture.create_from_image(img)
	_hd_cache[path] = out
	return out


func _is_water_cell(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < N and y < N and gen.terrain[y * N + x] == MapGen.WATER


func _ground_class(x: int, y: int, dry: FastNoiseLite) -> int:
	match gen.terrain[y * N + x]:
		MapGen.GRASS:
			return GT_DRY if dry.get_noise_2d(x, y) > 0.24 else GT_GRASS
		MapGen.DIRT:
			return GT_DIRT
		MapGen.WATER:
			return GT_WATER
		MapGen.BRIDGE, MapGen.BRIDGE_Y:
			return GT_BRIDGE
		MapGen.ROCK:
			return GT_ROCK
		MapGen.SHORE:
			return GT_SAND
		MapGen.FLOOR:
			return GT_FOREST
		MapGen.FARM:
			return GT_FARM
		MapGen.SWAMP:
			return GT_SWAMP
		MapGen.GOLD:
			return GT_GOLD
	return GT_GRASS


func _gv(vx: float, vy: float) -> Vector2:
	return IsoGrid.cell_to_world(Vector2(vx, vy))


## Distance (in cells) from every cell to the nearest non-water cell. Bridges count as land.
func _water_depth_map() -> PackedInt32Array:
	var dist := PackedInt32Array()
	dist.resize(N * N)
	var queue := PackedInt32Array()
	for i in N * N:
		var t := gen.terrain[i]
		if t == MapGen.WATER:
			dist[i] = 9999
		else:
			dist[i] = 0
			queue.append(i)
	var head := 0
	while head < queue.size():
		var i := queue[head]
		head += 1
		var cx := i % N
		var cy := i / N
		var nd := dist[i] + 1
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nx: int = cx + d.x
			var ny: int = cy + d.y
			if nx < 0 or ny < 0 or nx >= N or ny >= N:
				continue
			var ni := ny * N + nx
			if dist[ni] > nd:
				dist[ni] = nd
				queue.append(ni)
	return dist


func _build_tiles() -> void:
	ground = Node2D.new()
	ground.name = "IsoTerrain"
	add_child(ground)
	var dry := FastNoiseLite.new()
	dry.seed = Settings.map_seed + 7
	dry.frequency = 0.035
	var light := FastNoiseLite.new()
	light.seed = Settings.map_seed + 11
	light.frequency = 0.045
	var light2 := FastNoiseLite.new()
	light2.seed = Settings.map_seed + 12
	light2.frequency = 0.16
	var V := N + 1
	# World position + smooth brightness for every grid vertex (shared by neighbouring tiles).
	var wv := PackedVector2Array()
	wv.resize(V * V)
	var lum := PackedFloat32Array()
	lum.resize(V * V)
	for vy in V:
		for vx in V:
			var vi := vy * V + vx
			wv[vi] = Vector2((vx - vy) * 32.0, (vx + vy) * 16.0)
			lum[vi] = 1.0 + light.get_noise_2d(vx, vy) * 0.10 + light2.get_noise_2d(vx, vy) * 0.035
	var cls := PackedInt32Array()
	cls.resize(N * N)
	for y in N:
		for x in N:
			cls[y * N + x] = _ground_class(x, y, dry)
	var depth := _water_depth_map()
	var tex_by_class: Array = []
	for tname in GT_TEX:
		tex_by_class.append(_hd(HD + "tex/%s.png" % tname))
	var deep_tex := _hd(HD + "tex/water_deep.png")
	var bridge_x := load("res://assets/terrain_iso/bridge_x.png") as Texture2D
	var bridge_y := load("res://assets/terrain_iso/bridge_y.png") as Texture2D
	var inv_cells := PackedFloat32Array()
	for c in GT_UV_CELLS:
		inv_cells.append(1.0 / float(c))
	var tints: Array = []
	for c in GT_TEX.size():
		tints.append(GT_TINT.get(c, Color(1, 1, 1, 1)))
	var DX := [1, -1, 0, 0]
	var DY := [0, 0, 1, -1]
	var chunks: Dictionary = {}
	for y in N:
		for x in N:
			var key := Vector2i(x >> 4, y >> 4)
			var chunk: IsoWorldChunk
			if chunks.has(key):
				chunk = chunks[key]
			else:
				chunk = IsoWorldChunk.new()
				chunk.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
				chunk.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
				ground.add_child(chunk)
				chunks[key] = chunk
			var c: int = cls[y * N + x]
			var i00 := y * V + x
			var i10 := i00 + 1
			var i11 := i00 + V + 1
			var i01 := i00 + V
			var center := (wv[i00] + wv[i11]) * 0.5
			var inv: float = inv_cells[c]
			var tint: Color = tints[c]
			var l00 := lum[i00]
			var l10 := lum[i10]
			var l11 := lum[i11]
			var l01 := lum[i01]
			# ---- base diamond (top, right, bottom, left); 1.2% overlap hides hairlines
			chunk.add_quad(
				0,
				c,
				tex_by_class[c],
				center + (wv[i00] - center) * 1.012,
				center + (wv[i10] - center) * 1.012,
				center + (wv[i11] - center) * 1.012,
				center + (wv[i01] - center) * 1.012,
				Color(l00 * tint.r, l00 * tint.g, l00 * tint.b),
				Color(l10 * tint.r, l10 * tint.g, l10 * tint.b),
				Color(l11 * tint.r, l11 * tint.g, l11 * tint.b),
				Color(l01 * tint.r, l01 * tint.g, l01 * tint.b),
				Vector2(x, y) * inv,
				Vector2(x + 1, y) * inv,
				Vector2(x + 1, y + 1) * inv,
				Vector2(x, y + 1) * inv)
			if c == GT_BRIDGE:
				var bt := bridge_x if gen.terrain[y * N + x] == MapGen.BRIDGE else bridge_y
				chunk.add_tile(bt, center, center.y)
				continue
			if c == GT_WATER:
				# ---- deep-water overlay with a smooth per-vertex gradient
				var a00 := _deep_alpha(depth, x, y)
				var a10 := _deep_alpha(depth, x + 1, y)
				var a11 := _deep_alpha(depth, x + 1, y + 1)
				var a01 := _deep_alpha(depth, x, y + 1)
				if a00 + a10 + a11 + a01 > 0.0:
					var o := Vector2(0.37, 0.11)
					chunk.add_quad(
				1,
				100,
				deep_tex,
				wv[i00],
				wv[i10],
				wv[i11],
				wv[i01],
				Color(l00, l00, l00, a00),
				Color(l10, l10, l10, a10),
				Color(l11, l11, l11, a11),
				Color(l01, l01, l01, a01),
				Vector2(x, y) * 0.125 + o,
				Vector2(x + 1, y) * 0.125 + o,
				Vector2(x + 1, y + 1) * 0.125 + o,
				Vector2(x, y + 1) * 0.125 + o)
			var my_prio: int = GT_PRIO[c]
			if my_prio < 0:
				continue
			# ---- soft blends from higher-priority neighbours
			for d in 4:
				var nx: int = x + DX[d]
				var ny: int = y + DY[d]
				if nx < 0 or ny < 0 or nx >= N or ny >= N:
					continue
				var nc: int = cls[ny * N + nx]
				if nc == c:
					continue
				var np: int = GT_PRIO[nc]
				if np < 0 or np <= my_prio:
					continue
				var f0: int
				var f1: int
				var n0: int
				var n1: int
				if d == 0:
					f0 = i00
					f1 = i01
					n0 = i10
					n1 = i11
				elif d == 1:
					f0 = i10
					f1 = i11
					n0 = i00
					n1 = i01
				elif d == 2:
					f0 = i00
					f1 = i10
					n0 = i01
					n1 = i11
				else:
					f0 = i01
					f1 = i11
					n0 = i00
					n1 = i10
				var ninv: float = inv_cells[nc]
				var nt: Color = tints[nc]
				var ntex: Texture2D = tex_by_class[nc]
				var lf0 := lum[f0]
				var lf1 := lum[f1]
				var ln0 := lum[n0]
				var ln1 := lum[n1]
				var lm0 := (lf0 + ln0) * 0.5
				var lm1 := (lf1 + ln1) * 0.5
				var gf0 := Vector2(f0 % V, f0 / V)
				var gf1 := Vector2(f1 % V, f1 / V)
				var gn0 := Vector2(n0 % V, n0 / V)
				var gn1 := Vector2(n1 % V, n1 / V)
				var gm0 := (gf0 + gn0) * 0.5
				var gm1 := (gf1 + gn1) * 0.5
				var wm0 := (wv[f0] + wv[n0]) * 0.5
				var wm1 := (wv[f1] + wv[n1]) * 0.5
				chunk.add_quad(
				2 + np,
				nc,
				ntex,
				wv[f0],
				wv[f1],
				wm1,
				wm0,
				Color(lf0 * nt.r, lf0 * nt.g, lf0 * nt.b, 0.0),
				Color(lf1 * nt.r, lf1 * nt.g, lf1 * nt.b, 0.0),
				Color(lm1 * nt.r, lm1 * nt.g, lm1 * nt.b, BLEND_MID),
				Color(lm0 * nt.r, lm0 * nt.g, lm0 * nt.b, BLEND_MID),
				gf0 * ninv,
				gf1 * ninv,
				gm1 * ninv,
				gm0 * ninv)
				chunk.add_quad(
				2 + np,
				nc,
				ntex,
				wm0,
				wm1,
				wv[n1],
				wv[n0],
				Color(lm0 * nt.r, lm0 * nt.g, lm0 * nt.b, BLEND_MID),
				Color(lm1 * nt.r, lm1 * nt.g, lm1 * nt.b, BLEND_MID),
				Color(ln1 * nt.r, ln1 * nt.g, ln1 * nt.b, 1.0),
				Color(ln0 * nt.r, ln0 * nt.g, ln0 * nt.b, 1.0),
				gm0 * ninv,
				gm1 * ninv,
				gn1 * ninv,
				gn0 * ninv)
		# keep the app responsive while the map is built
		if y % 8 == 7:
			await get_tree().process_frame
	for key in chunks:
		chunks[key].finish()
	# Draw neighbouring chunks in isometric depth bands.
	var chunk_keys: Array = chunks.keys()
	chunk_keys.sort_custom(func(a: Vector2i, b: Vector2i):
		var da: int = a.x + a.y
		var db: int = b.x + b.y
		if da != db:
			return da < db
		return a.x < b.x)
	for i in chunk_keys.size():
		ground.move_child(chunks[chunk_keys[i]], i)


## Deep-water alpha at grid vertex (vx, vy): 0 next to land, 1 about 2 cells away from land.
func _deep_alpha(depth: PackedInt32Array, vx: int, vy: int) -> float:
	var best := 9999
	for oy in 2:
		for ox in 2:
			var cx := vx - 1 + ox
			var cy := vy - 1 + oy
			if cx >= 0 and cy >= 0 and cx < N and cy < N:
				best = mini(best, depth[cy * N + cx])
			else:
				best = 0
	return clampf((float(best) - 0.5) / 1.5, 0.0, 1.0)


func _build_start_markers() -> void:
	for team in 2:
		var m := Node2D.new()
		m.position = IsoGrid.cell_center(gen.starts[team])
		var col: Color = Settings.faction_color() if team == 0 else Color(0.25, 0.4, 0.9)
		m.draw.connect(_draw_start_marker.bind(m, col))
		add_child(m)


func _draw_start_marker(m: Node2D, col: Color) -> void:
	m.draw_arc(Vector2.ZERO, 136.0, 0.0, TAU, 48, Color(col.r, col.g, col.b, 0.55), 3.0)
	m.draw_rect(Rect2(-2, -34, 3, 34), Color(0.35, 0.22, 0.1))
	m.draw_rect(Rect2(1, -34, 20, 13), col)


const DECOR_SPRITES := {
	MapGen.D_FLOWERS: "wildflowers", MapGen.D_BERRY: "bush_berry", MapGen.D_BLOOM: "bush_flower",
	MapGen.D_TWIG: "bush_twig", MapGen.D_TUFT: "tuft", MapGen.D_MUSH: "mushrooms",
	MapGen.D_HAY: "haystack", MapGen.D_SCARE: "scarecrow", MapGen.D_STUMP: "stump",
	MapGen.D_LOG: "log", MapGen.D_PILLAR: "pillar", MapGen.D_SKULL: "skull",
	MapGen.D_CART: "cart_hay", MapGen.D_WAGON: "wagon", MapGen.D_CARTB: "cart_broken",
	MapGen.D_TORCH: "torch", MapGen.D_BUSHT: "bush_tall", MapGen.D_FENCE: "fence",
}


func _spr(sprite_name: String) -> Texture2D:
	return _hd(HD + "obj/%s.png" % sprite_name)


func _build_objects() -> void:
	if not is_instance_valid(chunk_root):
		chunk_root = Node2D.new()
		chunk_root.name = "IsoEnvironment"
		add_child(chunk_root)
	else:
		for old_layer in chunk_root.get_children():
			old_layer.queue_free()
	var oaks: Array[Texture2D] = [_spr("tree_oak_0"), _spr("tree_oak_1"), _spr("tree_oak_2")]
	var pines: Array[Texture2D] = [_spr("tree_pine_0"), _spr("tree_pine_1"), _spr("tree_pine_2")]
	var deads: Array[Texture2D] = [_spr("tree_dead_0"), _spr("tree_dead_1")]
	var peaks: Array[Texture2D] = [_spr("peak_0"), _spr("peak_1"), _spr("peak_2"), _spr("peak_3")]
	var decor_tex := {}
	for k in DECOR_SPRITES:
		decor_tex[k] = _spr(DECOR_SPRITES[k])
	var nugget_tex := load("res://assets/terrain_iso/gold_nugget.png") as Texture2D
	# Environment sprites share one depth-sorted draw list. Chunk-local sorting
	# can incorrectly place a tall tree behind a sprite in the next chunk.
	var depth_layer := IsoWorldChunk.new()
	depth_layer.name = "GlobalEnvironmentDepth"
	depth_layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	chunk_root.add_child(depth_layer)
	for y in N:
		for x in N:
			var i := y * N + x
			var dc := gen.decor[i]
			var o := gen.objects[i]
			if dc == MapGen.D_NONE and o == MapGen.O_NONE:
				continue
			var dpos := Vector2((x - y) * 32.0, (x + y + 1) * 16.0)
			if dc == MapGen.D_NUGGET:
				depth_layer.add_item(nugget_tex, dpos - Vector2(nugget_tex.get_width() * 0.5, nugget_tex.get_height() * 0.6), dpos.y - 24.0)
			elif dc == MapGen.D_FLOWERS:
				var ft: Texture2D = decor_tex[dc]
				depth_layer.add_item(ft, dpos - Vector2(ft.get_width() * 0.5, ft.get_height() * 0.6), dpos.y - 24.0)
			elif dc != MapGen.D_NONE and decor_tex.has(dc):
				var st: Texture2D = decor_tex[dc]
				depth_layer.add_item(st, dpos + Vector2(0, 4) - Vector2(st.get_width() * 0.5, st.get_height() - 2), dpos.y + 4.0)
			if o == MapGen.O_NONE:
				continue
			var h := MapGen.hash2(x, y, 3)
			var h2 := MapGen.hash2(x, y, 4)
			var cell_pos := dpos
			var tex: Texture2D
			var foot: Vector2
			var pos := cell_pos
			if o == MapGen.O_TREE:
				var on_forest := gen.terrain[i] == MapGen.FLOOR
				if h2 > 0.975:
					tex = deads[int(h * 2.0) % 2]
				elif on_forest:
					tex = pines[int(h * 3.0) % 3] if h2 < 0.55 else oaks[int(h * 3.0) % 3]
				else:
					tex = oaks[int(h * 3.0) % 3] if h2 < 0.6 else pines[int(h * 3.0) % 3]
				foot = Vector2(tex.get_width() * 0.5, tex.get_height() - 3)
				pos += Vector2(0, 1)
			elif o == MapGen.O_PEAK:
				tex = peaks[int(h * 4.0) % 4]
				foot = Vector2(tex.get_width() * 0.5, tex.get_height() - 2)
			else:
				continue
			depth_layer.add_item(tex, pos - foot, pos.y)
	depth_layer.finish()


func _setup_astar() -> void:
	astar = AStarGrid2D.new()
	astar.region = Rect2i(0, 0, N, N)
	astar.cell_size = Vector2(1, 1)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.update()
	for y in N:
		for x in N:
			if gen.is_solid(x, y):
				astar.set_point_solid(Vector2i(x, y), true)


func _setup_camera() -> void:
	cam = Camera2D.new()
	cam.zoom = Vector2(1.2, 1.2)
	cam.position = IsoGrid.cell_center(gen.starts[0]) + Vector2(0, 60)
	add_child(cam)
	cam.make_current()
	_clamp_cam()


# ================================================================== units
func _unit_texture(kind: String, team: int) -> Texture2D:
	var key := "%s_%d" % [kind, team]
	if not _unit_tex.has(key):
		var col: Color = Settings.faction_color() if team == 0 else Color(0.2, 0.35, 0.85)
		_unit_tex[key] = ImageTexture.create_from_image(Art.make_unit(kind, col))
	return _unit_tex[key]


func _spawn_start_units() -> void:
	var kinds := ["worker", "worker", "worker", "worker", "worker", "worker",
		"spearman", "spearman", "spearman", "archer", "archer", "cavalry"]
	for team in 2:
		var cells := _formation_cells(gen.starts[team], kinds.size())
		for i in kinds.size():
			var u := Unit.new()
			unit_root.add_child(u)
			u.setup(kinds[i], team, _unit_texture(kinds[i], team), Art.unit_foot(kinds[i]))
			u.position = _cell_center(cells[i])
			units.append(u)


func _cell_center(c: Vector2i) -> Vector2:
	return IsoGrid.cell_center(c)


func world_to_cell(p: Vector2) -> Vector2i:
	var c := IsoGrid.world_to_cell(p)
	return Vector2i(clampi(c.x, 0, N - 1), clampi(c.y, 0, N - 1))


func _walkable(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < N and c.y < N and not astar.is_point_solid(c)


func _formation_cells(center: Vector2i, count: int) -> Array[Vector2i]:
	var res: Array[Vector2i] = []
	var r := 0
	while res.size() < count and r < 40:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var c := center + Vector2i(dx, dy)
				if _walkable(c):
					res.append(c)
		r += 1
	if res.is_empty():
		res.append(center)
	while res.size() < count:
		res.append(res[res.size() - 1])
	var out: Array[Vector2i] = []
	for i in count:
		out.append(res[i])
	return out


func _find_path(from_pos: Vector2, to_cell: Vector2i) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var a := world_to_cell(from_pos)
	if not _walkable(a):
		out.append(_cell_center(to_cell))
		return out
	var ids := astar.get_id_path(a, to_cell)
	for i in range(1, ids.size()):
		out.append(_cell_center(ids[i]))
	return out


func command_move(target: Vector2) -> void:
	if selected.is_empty():
		return
	var cells := _formation_cells(world_to_cell(target), selected.size())
	for i in selected.size():
		selected[i].set_path(_find_path(selected[i].position, cells[i]))
	_spawn_marker(target)


func _spawn_marker(pos: Vector2) -> void:
	var m := Node2D.new()
	m.position = pos
	m.z_index = 50
	m.draw.connect(func(): m.draw_arc(Vector2.ZERO, 12.0, 0.0, TAU, 20, Color(0.4, 1.0, 0.4), 2.5))
	add_child(m)
	var tw := create_tween()
	tw.tween_property(m, "modulate:a", 0.0, 0.5)
	tw.tween_callback(m.queue_free)


func _stop_selected() -> void:
	for u in selected:
		u.stop()


func _clear_building_selection() -> void:
	if selected_building != null and is_instance_valid(selected_building):
		selected_building.set_selected(false)
	selected_building = null
	_rally_mode = false


func _select(arr: Array) -> void:
	_clear_building_selection()
	for u in selected:
		u.set_selected(false)
	selected.clear()
	for u in arr:
		selected.append(u)
		u.set_selected(true)
	hud.update_selection(selected)


func _select_building(b: Building) -> void:
	for u in selected:
		u.set_selected(false)
	selected.clear()
	_clear_building_selection()
	selected_building = b
	b.set_selected(true)
	hud.update_selection([], b)


func select_all_own() -> void:
	var arr: Array = []
	for u in units:
		if u.team == 0:
			arr.append(u)
	_select(arr)


func _unit_at(world_pos: Vector2) -> Unit:
	var best: Unit = null
	var best_d := 30.0
	for u in units:
		if u.team != 0:
			continue
		var d := (u.position + Vector2(0, -12)).distance_to(world_pos)
		if d < best_d:
			best_d = d
			best = u
	return best


func _screen_to_world(p: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform().affine_inverse() * p


# ================================================================== camera
func _set_zoom(z: float) -> void:
	z = clampf(z, MIN_ZOOM, MAX_ZOOM)
	cam.zoom = Vector2(z, z)
	_clamp_cam()


func _clamp_cam() -> void:
	var half := get_viewport_rect().size / (2.0 * cam.zoom.x)
	var center := IsoGrid.map_center()
	# Keep the entire camera viewport inside the projected map diamond.
	var margin := half.x / (N * ISO_TILE_W * 0.5) + half.y / (N * ISO_TILE_H * 0.5)
	var limit := maxf(0.0, 1.0 - margin)
	var offset := cam.position - center
	var diamond_distance := absf(offset.x) / (N * ISO_TILE_W * 0.5) + absf(offset.y) / (N * ISO_TILE_H * 0.5)
	if diamond_distance > limit and diamond_distance > 0.0:
		offset *= limit / diamond_distance
		cam.position = center + offset


func _jump_to(p: Vector2) -> void:
	cam.position = p
	_clamp_cam()


func _process(delta: float) -> void:
	if not _ready_done:
		return
	var kb := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if kb != Vector2.ZERO:
		cam.position += kb * 700.0 * delta / cam.zoom.x
		_clamp_cam()
	game_time += delta
	session_elapsed += delta / maxf(Engine.time_scale, 0.001)
	var hour := _game_hour()
	canvas_mod.color = _day_color(hour)
	_hud_acc += delta
	if _hud_acc >= 0.25:
		_hud_acc = 0.0
		hud.update_clock(session_elapsed, _is_night(hour))
		if selected_building != null and is_instance_valid(selected_building):
			var b := selected_building
			if b.queue.is_empty():
				hud.set_production("", 0.0)
			else:
				hud.set_production("%s: %s x%d" % [Settings.t("training"), Settings.t(b.queue[0]), b.queue.size()], b.current_fraction())
	if _mode == Mode.PENDING and Time.get_ticks_msec() - _press_t > LONG_PRESS_MS:
		_mode = Mode.BOX_READY
		Input.vibrate_handheld(25)


# ================================================================== input
func _input(event: InputEvent) -> void:
	if not _ready_done:
		return
	if event is InputEventScreenTouch:
		_on_touch(event as InputEventScreenTouch)
	elif event is InputEventScreenDrag:
		_on_drag(event as InputEventScreenDrag)
	elif event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.keycode >= KEY_1 and k.keycode <= KEY_6:
			var gi := int(k.keycode) - int(KEY_1)
			if k.ctrl_pressed or k.shift_pressed:
				_group_assign(gi)
			else:
				_group_select(gi)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if not mb.pressed:
			return
		if hud.blocks(mb.position):
			return
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_set_zoom(cam.zoom.x * 1.1)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_set_zoom(cam.zoom.x / 1.1)
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			var rp := _screen_to_world(mb.position)
			if selected_building != null:
				_set_rally(rp)
			else:
				command_move(rp)


func _on_touch(e: InputEventScreenTouch) -> void:
	if e.pressed:
		if hud.blocks(e.position):
			_ui_touches[e.index] = true
			return
		_touches[e.index] = e.position
		if _touches.size() == 1:
			_mode = Mode.PENDING
			_press_pos = e.position
			_press_t = Time.get_ticks_msec()
		elif _touches.size() >= 2:
			_mode = Mode.PINCH
			_pinch_prev = _pinch_dist()
			_has_pinch_mid = false
			hud.set_box(Rect2(), false)
	else:
		if _ui_touches.has(e.index):
			_ui_touches.erase(e.index)
			return
		if not _touches.has(e.index):
			return
		_touches.erase(e.index)
		if _touches.is_empty():
			if _mode == Mode.PENDING or _mode == Mode.BOX_READY:
				_on_tap(e.position)
			elif _mode == Mode.BOX:
				_finish_box(e.position)
			_mode = Mode.NONE
			_has_pinch_mid = false
		elif _mode == Mode.PINCH and _touches.size() == 1:
			_mode = Mode.IGNORE


func _on_drag(d: InputEventScreenDrag) -> void:
	if _ui_touches.has(d.index) or not _touches.has(d.index):
		return
	_touches[d.index] = d.position
	if _mode == Mode.PENDING:
		if d.position.distance_to(_press_pos) > 18.0:
			_mode = Mode.PAN
	elif _mode == Mode.BOX_READY:
		_mode = Mode.BOX
	if _mode == Mode.PAN:
		cam.position -= d.relative / cam.zoom.x
		_clamp_cam()
	elif _mode == Mode.BOX:
		hud.set_box(Rect2(_press_pos, Vector2.ZERO).expand(d.position), true)
	elif _mode == Mode.PINCH and _touches.size() >= 2:
		var dist := _pinch_dist()
		if _pinch_prev > 1.0 and dist > 1.0:
			_set_zoom(cam.zoom.x * dist / _pinch_prev)
		_pinch_prev = dist
		var mid := _pinch_center()
		if _has_pinch_mid:
			cam.position -= (mid - _pinch_mid) / cam.zoom.x
			_clamp_cam()
		_pinch_mid = mid
		_has_pinch_mid = true


func _pinch_dist() -> float:
	var ids := _touches.keys()
	if ids.size() < 2:
		return 0.0
	var a: Vector2 = _touches[ids[0]]
	var b: Vector2 = _touches[ids[1]]
	return a.distance_to(b)


func _pinch_center() -> Vector2:
	var ids := _touches.keys()
	var a: Vector2 = _touches[ids[0]]
	var b: Vector2 = _touches[ids[1]]
	return (a + b) * 0.5


func _on_tap(pos: Vector2) -> void:
	var wp := _screen_to_world(pos)
	var u := _unit_at(wp)
	if u != null:
		var now := Time.get_ticks_msec()
		if u == _last_tap_unit and now - _last_tap_t < 400:
			_select_same_kind_on_screen(u.kind)
		else:
			_select([u])
		_last_tap_unit = u
		_last_tap_t = now
		return
	var b := _building_at(wp)
	if b != null:
		_select_building(b)
		_last_tap_unit = null
		return
	_last_tap_unit = null
	if _rally_mode and selected_building != null:
		_set_rally(wp)
		return
	if not selected.is_empty():
		command_move(wp)


func _select_same_kind_on_screen(kind: String) -> void:
	var ct := get_viewport().get_canvas_transform()
	var vp := get_viewport_rect()
	var arr: Array = []
	for u in units:
		if u.team == 0 and u.kind == kind and vp.has_point(ct * u.position):
			arr.append(u)
	_select(arr)


func _finish_box(end_pos: Vector2) -> void:
	hud.set_box(Rect2(), false)
	var r := Rect2(_press_pos, Vector2.ZERO).expand(end_pos)
	var ct := get_viewport().get_canvas_transform()
	var arr: Array = []
	for u in units:
		if u.team == 0 and r.has_point(ct * (u.position + Vector2(0, -12))):
			arr.append(u)
	_select(arr)


func save_game() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("game", "map_seed", Settings.map_seed)
	cfg.set_value("game", "game_time", game_time)
	cfg.set_value("game", "session_elapsed", session_elapsed)
	cfg.set_value("game", "gold", economy.get_gold(0))
	cfg.set_value("game", "pop_cap", pop_cap)
	var saved_units: Array[Dictionary] = []
	for u in units:
		if is_instance_valid(u):
			saved_units.append({
				"kind": u.kind,
				"team": u.team,
				"x": u.position.x,
				"y": u.position.y
			})
	cfg.set_value("game", "units", saved_units)
	var saved_buildings: Array[Dictionary] = []
	for b in buildings:
		if is_instance_valid(b):
			saved_buildings.append({
				"kind": b.kind,
				"team": b.team,
				"hp": b.hp,
				"x": b.position.x,
				"y": b.position.y,
				"has_rally": b.has_rally,
				"rally_x": b.rally.x,
				"rally_y": b.rally.y,
				"queue": b.queue.duplicate(),
				"progress": b.progress
			})
	cfg.set_value("game", "buildings", saved_buildings)
	if cam != null:
		cfg.set_value("game", "camera_x", cam.position.x)
		cfg.set_value("game", "camera_y", cam.position.y)
		cfg.set_value("game", "camera_zoom", cam.zoom.x)
	var err := cfg.save("user://savegame.cfg")
	if err == OK:
		hud.toast("Game saved successfully")
	else:
		hud.toast("Save failed (%d)" % err)


func _quit_to_menu() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


# ================================================================== day / night + groups
func _game_hour() -> float:
	# the game starts at 06:00
	return fmod(6.0 + game_time / DAY_LENGTH * 24.0, 24.0)


func _is_night(h: float) -> bool:
	return h >= 19.5 or h < 5.5


func _day_color(h: float) -> Color:
	var night := Color(0.34, 0.4, 0.66)
	var dawn := Color(1.0, 0.8, 0.66)
	var day := Color(1, 1, 1)
	if h < 4.5 or h >= 20.0:
		return night
	elif h < 6.5:
		return night.lerp(dawn, (h - 4.5) / 2.0)
	elif h < 8.0:
		return dawn.lerp(day, (h - 6.5) / 1.5)
	elif h < 17.0:
		return day
	elif h < 18.5:
		return day.lerp(dawn, (h - 17.0) / 1.5)
	return dawn.lerp(night, (h - 18.5) / 1.5)


func _group_assign(i: int) -> void:
	if selected.is_empty():
		hud.toast(Settings.t("group_empty"))
		return
	groups[i] = selected.duplicate()
	hud.set_group_count(i, selected.size())
	hud.toast("%s %d" % [Settings.t("group_set"), i + 1])


func _group_select(i: int) -> void:
	var valid: Array = []
	for u in groups[i]:
		if is_instance_valid(u):
			valid.append(u)
	groups[i] = valid
	if valid.is_empty():
		hud.toast(Settings.t("group_empty"))
		return
	_select(valid)


# ================================================================== buildings, economy
func _spawn_palaces() -> void:
	for team in 2:
		var col: Color = Settings.faction_color() if team == 0 else Color(0.2, 0.35, 0.85)
		var b := Building.new()
		building_root.add_child(b)
		var top_left: Vector2i = gen.starts[team] - Vector2i(2, 2)
		b.setup("palace", team, ImageTexture.create_from_image(Art.make_palace(col)), Art.palace_foot(), top_left, Vector2i(4, 4))
		b.position = IsoGrid.cell_to_world(Vector2(top_left.x + 2.0, top_left.y + 4.0))
		b.unit_trained.connect(_on_unit_trained)
		buildings.append(b)
		for dy in 4:
			for dx in 4:
				astar.set_point_solid(top_left + Vector2i(dx, dy), true)


func _building_at(world_pos: Vector2) -> Building:
	for b in buildings:
		if b.team == 0 and b.sprite_rect().has_point(world_pos):
			return b
	return null


func pop_used() -> int:
	var n := 0
	for u in units:
		if u.team == 0:
			n += 1
	for b in buildings:
		if b.team == 0:
			n += b.queue.size()
	return n


func _on_gold_changed(player_id: int, new_amount: int, _delta: int) -> void:
	if player_id == 0 and is_instance_valid(hud):
		hud.set_gold(new_amount)


func _on_train(kind: String) -> void:
	var b := selected_building
	if b == null or b.team != 0:
		return
	if b.queue.size() >= 5:
		hud.toast(Settings.t("queue_full"))
		return
	if pop_used() >= pop_cap:
		hud.toast(Settings.t("pop_full"))
		return
	var cost := int(EconomyManager.UNIT_GOLD_COSTS.get(kind, 0))
	if not economy.spend(0, cost):
		hud.toast("Not enough Gold (need %d)" % cost)
		return
	b.enqueue(kind)
	hud.update_pop()


func _on_rally() -> void:
	if selected_building == null:
		return
	_rally_mode = true
	hud.toast(Settings.t("rally_hint"))


func _set_rally(p: Vector2) -> void:
	if selected_building == null:
		return
	selected_building.set_rally(_cell_center(world_to_cell(p)))
	_rally_mode = false
	hud.toast(Settings.t("rally_set"))


func _on_unit_trained(b: Building, kind: String) -> void:
	var spawn_cell := _formation_cells(Vector2i(b.cell.x + 2, b.cell.y + 4), 1)[0]
	var u := Unit.new()
	unit_root.add_child(u)
	u.setup(kind, b.team, _unit_texture(kind, b.team), Art.unit_foot(kind))
	u.position = _cell_center(spawn_cell)
	units.append(u)
	if b.has_rally:
		u.set_path(_find_path(u.position, world_to_cell(b.rally)))
	hud.update_pop()
