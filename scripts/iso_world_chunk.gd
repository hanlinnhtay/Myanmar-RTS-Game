class_name IsoWorldChunk
extends Node2D
## Static terrain and environment batch for one logical 16x16 chunk.
## v0.3.2: ground quads are packed into flat arrays and drawn as ONE mesh per
## (layer, texture). Very low memory and fast to build (no per-polygon objects).
var tiles: Array = []
var items: Array = []
var buckets: Dictionary = {}   # key -> {tex, v, c, u, i}
var meshes: Array = []         # [mesh, texture] in draw order

func add_tile(tex: Texture2D, center: Vector2, sort_y: float) -> void:
	tiles.append([sort_y, tex, center])

func add_item(tex: Texture2D, top_left: Vector2, sort_y: float) -> void:
	items.append([sort_y, tex, top_left])

## One textured quad. layer 0 = base ground, 1 = deep water, 2+ = blend overlays.
func add_quad(layer: int, tex_id: int, tex: Texture2D,
		p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2,
		c0: Color, c1: Color, c2: Color, c3: Color,
		u0: Vector2, u1: Vector2, u2: Vector2, u3: Vector2) -> void:
	var k := layer * 1000 + tex_id
	var b: Dictionary
	if buckets.has(k):
		b = buckets[k]
	else:
		b = {"tex": tex, "v": PackedVector2Array(), "c": PackedColorArray(), "u": PackedVector2Array(), "i": PackedInt32Array()}
		buckets[k] = b
	var base: int = b["v"].size()
	b["v"].append(p0)
	b["v"].append(p1)
	b["v"].append(p2)
	b["v"].append(p3)
	b["c"].append(c0)
	b["c"].append(c1)
	b["c"].append(c2)
	b["c"].append(c3)
	b["u"].append(u0)
	b["u"].append(u1)
	b["u"].append(u2)
	b["u"].append(u3)
	b["i"].append(base)
	b["i"].append(base + 1)
	b["i"].append(base + 2)
	b["i"].append(base)
	b["i"].append(base + 2)
	b["i"].append(base + 3)

func _sorted_by_y(arr: Array) -> Array:
	var n := arr.size()
	var keys := PackedFloat64Array()
	keys.resize(n)
	for i in n:
		keys[i] = (float(arr[i][0]) + 500.0) * 100000.0 + float(i)
	keys.sort()
	var out: Array = []
	out.resize(n)
	for i in n:
		out[i] = arr[int(fmod(keys[i], 100000.0))]
	return out

func finish() -> void:
	var keys: Array = buckets.keys()
	keys.sort()
	meshes.clear()
	for k in keys:
		var b: Dictionary = buckets[k]
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = b["v"]
		arrays[Mesh.ARRAY_COLOR] = b["c"]
		arrays[Mesh.ARRAY_TEX_UV] = b["u"]
		arrays[Mesh.ARRAY_INDEX] = b["i"]
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		meshes.append([mesh, b["tex"]])
	buckets.clear()
	if tiles.size() > 1:
		tiles = _sorted_by_y(tiles)
	if items.size() > 1:
		items = _sorted_by_y(items)
	queue_redraw()

func _draw() -> void:
	for m in meshes:
		draw_mesh(m[0], m[1])
	for tile in tiles:
		draw_texture_rect(tile[1], Rect2(tile[2] - Vector2(33, 17), Vector2(66, 34)), false)
	for item in items:
		draw_texture(item[1], item[2])
