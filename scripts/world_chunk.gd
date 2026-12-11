class_name WorldChunk
extends Node2D
## Draws all static objects (trees, ore, peaks) of one 16x16 tile chunk.
## Godot culls off-screen chunks automatically.

var items: Array = []


func add_item(tex: Texture2D, draw_pos: Vector2, sort_y: float) -> void:
	items.append([sort_y, tex, draw_pos])


func finish() -> void:
	items.sort_custom(func(a, b): return a[0] < b[0])
	queue_redraw()


func _draw() -> void:
	for it in items:
		draw_texture(it[1], it[2])
