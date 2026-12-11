class_name Minimap
extends Control
## Logical-grid minimap. World-space markers are converted through IsoGrid.
signal jump_requested(world_pos: Vector2)
const GRID_SIZE := 192.0
var tex: Texture2D
var game: Node
var _acc := 0.0

func _ready() -> void:
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(150, 150)
	mouse_filter = Control.MOUSE_FILTER_STOP

func _process(delta: float) -> void:
	_acc += delta
	if _acc > 0.2:
		_acc = 0.0
		queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			_jump(mb.position)
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if mm.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_jump(mm.position)

func _jump(p: Vector2) -> void:
	var f := (p / size).clamp(Vector2.ZERO, Vector2.ONE)
	jump_requested.emit(IsoGrid.cell_to_world(f * GRID_SIZE))

func _map_point(world_pos: Vector2) -> Vector2:
	var cell := IsoGrid.world_to_cell(world_pos)
	return (Vector2(cell) / GRID_SIZE).clamp(Vector2.ZERO, Vector2.ONE) * size

func _draw() -> void:
	if tex != null:
		draw_texture_rect(tex, Rect2(Vector2.ZERO, size), false)
	if game == null or not is_instance_valid(game):
		return
	for u in game.units:
		var c := Color(1.0, 0.25, 0.2) if u.team == 0 else Color(0.35, 0.55, 1.0)
		draw_rect(Rect2(_map_point(u.position) - Vector2(1.5, 1.5), Vector2(3, 3)), c)
	for b in game.buildings:
		var bc := Color(1.0, 0.25, 0.2) if b.team == 0 else Color(0.35, 0.55, 1.0)
		draw_rect(Rect2(_map_point(b.position) - Vector2(4, 4), Vector2(8, 8)), bc)
	var cam: Camera2D = game.cam
	if cam != null:
		var half: Vector2 = get_viewport_rect().size / (2.0 * cam.zoom.x)
		var pts := PackedVector2Array([
			_map_point(cam.position + Vector2(-half.x, -half.y)),
			_map_point(cam.position + Vector2(half.x, -half.y)),
			_map_point(cam.position + Vector2(half.x, half.y)),
			_map_point(cam.position + Vector2(-half.x, half.y)),
			_map_point(cam.position + Vector2(-half.x, -half.y))
		])
		draw_polyline(pts, Color(1, 1, 1, 0.9), 1.5, true)
