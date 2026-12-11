class_name Unit
extends Node2D

const SPEEDS := {"worker": 85.0, "spearman": 90.0, "archer": 90.0, "cavalry": 150.0}

var team := 0
var kind := "worker"
var speed := 85.0
var path: Array[Vector2] = []
var selected := false
var tex: Texture2D
var foot := Vector2.ZERO
var facing_left := false


func setup(k: String, t: int, texture: Texture2D, foot_point: Vector2) -> void:
	kind = k
	team = t
	tex = texture
	foot = foot_point
	speed = SPEEDS.get(k, 85.0)
	queue_redraw()


func set_selected(v: bool) -> void:
	selected = v
	queue_redraw()


func set_path(p: Array[Vector2]) -> void:
	path = p


func stop() -> void:
	path.clear()


func _process(delta: float) -> void:
	if path.is_empty():
		return
	var step := speed * delta
	while step > 0.0 and not path.is_empty():
		var target: Vector2 = path[0]
		var to_t := target - position
		var dist := to_t.length()
		if dist <= step:
			position = target
			step -= dist
			path.pop_front()
		else:
			position += to_t / dist * step
			step = 0.0
			var left := to_t.x < -0.5
			if absf(to_t.x) > 0.5 and left != facing_left:
				facing_left = left
				queue_redraw()


func _draw() -> void:
	if selected:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
		draw_arc(Vector2.ZERO, 15.0, 0.0, TAU, 28, Color(0.35, 1.0, 0.35), 2.5)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if tex == null:
		return
	if facing_left:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1.0, 1.0))
	draw_texture(tex, -foot)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
