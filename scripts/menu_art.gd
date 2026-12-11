extends Control
## Right-hand artwork of the main menu.
## Put your own splash image at res://assets/menu_bg.png and it is used instead.

var _tex: Texture2D


func _ready() -> void:
	if ResourceLoader.exists("res://assets/menu_bg.png"):
		_tex = load("res://assets/menu_bg.png")


func _draw() -> void:
	var w := size.x
	var h := size.y
	var gold := Color(0.93, 0.75, 0.3)
	if _tex != null:
		draw_texture_rect(_tex, Rect2(Vector2.ZERO, size), false)
		draw_rect(Rect2(Vector2.ZERO, size), gold, false, 3.0)
		return
	# sky gradient
	var bands := 28
	for i in bands:
		var k := float(i) / float(bands - 1)
		var col := Color(0.28, 0.05, 0.12).lerp(Color(0.98, 0.52, 0.16), pow(k, 1.4))
		draw_rect(Rect2(0, h * 0.7 * float(i) / bands, w, h * 0.7 / bands + 1.0), col)
	# sun
	draw_circle(Vector2(w * 0.5, h * 0.64), h * 0.12, Color(1.0, 0.86, 0.45))
	# far mountains
	draw_colored_polygon(PackedVector2Array([
		Vector2(0, h * 0.7), Vector2(w * 0.12, h * 0.55), Vector2(w * 0.24, h * 0.66),
		Vector2(w * 0.38, h * 0.5), Vector2(w * 0.55, h * 0.68), Vector2(w * 0.72, h * 0.54),
		Vector2(w * 0.88, h * 0.65), Vector2(w, h * 0.56), Vector2(w, h * 0.72), Vector2(0, h * 0.72),
	]), Color(0.32, 0.12, 0.2))
	# pagoda silhouette
	var cx := w * 0.5
	var base_y := h * 0.78
	var dark := Color(0.12, 0.03, 0.05)
	var tw := w * 0.36
	for i in 5:
		var tier_w := tw * (1.0 - i * 0.17)
		var tier_h := h * 0.065
		var y := base_y - tier_h * (i + 1)
		draw_colored_polygon(PackedVector2Array([
			Vector2(cx - tier_w * 0.5 - 14, y + tier_h), Vector2(cx - tier_w * 0.4, y),
			Vector2(cx + tier_w * 0.4, y), Vector2(cx + tier_w * 0.5 + 14, y + tier_h),
		]), dark)
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx - 9, base_y - h * 0.33), Vector2(cx, base_y - h * 0.46), Vector2(cx + 9, base_y - h * 0.33),
	]), dark)
	# foreground
	draw_rect(Rect2(0, h * 0.78, w, h * 0.22), dark)
	draw_rect(Rect2(Vector2.ZERO, size), gold, false, 3.0)
