class_name Building
extends Node2D
## A building. Node position = bottom-centre of its tile footprint.

signal unit_trained(building: Building, kind: String)

const TRAIN_TIME := {"worker": 8.0}

var kind := "palace"
var team := 0
var max_hp := 1500.0
var hp := 1500.0
var selected := false
var tex: Texture2D
var foot := Vector2.ZERO
var cell := Vector2i.ZERO          # top-left tile
var size_cells := Vector2i(4, 4)
var rally := Vector2.ZERO
var has_rally := false
var queue: Array[String] = []
var progress := 0.0


func setup(k: String, t: int, texture: Texture2D, foot_point: Vector2, top_left: Vector2i, size_tiles: Vector2i) -> void:
	kind = k
	team = t
	tex = texture
	foot = foot_point
	cell = top_left
	size_cells = size_tiles
	queue_redraw()


func sprite_rect() -> Rect2:
	return Rect2(position - foot, tex.get_size())


func set_selected(v: bool) -> void:
	selected = v
	queue_redraw()


func set_rally(p: Vector2) -> void:
	rally = p
	has_rally = true
	queue_redraw()


func enqueue(unit_kind: String) -> void:
	queue.append(unit_kind)


func current_fraction() -> float:
	if queue.is_empty():
		return 0.0
	return clampf(progress / float(TRAIN_TIME.get(queue[0], 8.0)), 0.0, 1.0)


func _process(delta: float) -> void:
	if queue.is_empty():
		return
	progress += delta
	if progress >= float(TRAIN_TIME.get(queue[0], 8.0)):
		progress = 0.0
		var k: String = queue.pop_front()
		unit_trained.emit(self, k)


func _draw() -> void:
	if tex != null:
		draw_texture(tex, -foot)
	if selected:
		var tl := IsoGrid.cell_to_world(Vector2(cell)) - position
		var tr := IsoGrid.cell_to_world(Vector2(cell + Vector2i(size_cells.x, 0))) - position
		var br := IsoGrid.cell_to_world(Vector2(cell + size_cells)) - position
		var bl := IsoGrid.cell_to_world(Vector2(cell + Vector2i(0, size_cells.y))) - position
		draw_polyline(PackedVector2Array([tl, tr, br, bl, tl]), Color(0.4, 1.0, 0.4, 0.9), 2.0, true)
		if has_rally:
			var r := to_local(rally)
			draw_line(Vector2.ZERO, r, Color(0.4, 1.0, 0.4, 0.6), 2.0)
			draw_line(r, r + Vector2(0, -28), Color(0.45, 0.3, 0.15), 2.0)
			draw_rect(Rect2(r.x, r.y - 28, 15, 10), Color(0.4, 1.0, 0.4))
