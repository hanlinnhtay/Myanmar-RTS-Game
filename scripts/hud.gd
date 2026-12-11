class_name Hud
extends CanvasLayer
## In-game HUD, Rusted-Warfare style transparent side panel.
## Right panel (top -> bottom): team, one-line clock, gold, minimap,
##   [selection header + health bar + command grid + production] (only when something is selected),
##   control groups 1-6.
## A "<" ">" tab on the middle of the panel edge hides / shows the panel.

signal deselect_requested
signal stop_requested
signal select_all_requested
signal quit_requested
signal jump_requested(world_pos: Vector2)
signal group_select(index: int)
signal group_assign(index: int)
signal train_requested(kind: String)
signal rally_requested
signal save_requested

const SPEEDS := [1.0, 2.0, 3.0]
const SIDE_W := 216.0
const SIDE_M := 8.0
const TOGGLE_W := 30.0
const GROUP_COUNT := 6
const HOLD_MS := 500

const BUILDINGS := ["palace", "barracks", "stable", "temple", "harbor", "siege", "wall", "gate",
	"bow_tower", "cannon_tower", "house", "farm", "granary", "lumber", "quarry", "mine"]
const COMMANDS := ["cmd_stop", "cmd_patrol", "cmd_aggr", "cmd_def", "cmd_hold", "f_line", "f_block", "f_circle"]
const NAMES := {
	"palace": ["Palace", "နန်းတော်"], "barracks": ["Barracks", "လူထုတ်ရုံ"], "stable": ["Stable", "ဆင်မြင်းရုံ"],
	"temple": ["Temple", "ဘုရားကျောင်း"], "harbor": ["Harbor", "ဆိပ်ကမ်း"], "siege": ["Siege", "အမြှောက်ရုံ"],
	"wall": ["Wall", "တံတိုင်း"], "gate": ["Gate", "တံခါး"], "bow_tower": ["Bow Tower", "လေးမျှော်စင်"],
	"cannon_tower": ["Cannon Tower", "အမြှောက်မျှော်စင်"], "house": ["House", "အိမ်"], "farm": ["Farm", "လယ်"],
	"granary": ["Granary", "ကျီ"], "lumber": ["Lumber", "သစ်ခုတ်ရုံ"], "quarry": ["Quarry", "ကျောက်တွင်း"],
	"mine": ["Mine", "သတ္တုတွင်း"],
	"worker": ["Worker", "အလုပ်သမား"], "swordsman": ["Sword", "ဓားစစ်သည်"], "spearman": ["Spear", "လှံစစ်သည်"],
	"archer": ["Archer", "လေးစစ်သည်"], "shieldman": ["Shield", "ဒိုင်းစစ်သည်"], "elephant": ["Elephant", "တိုက်ဆင်"],
	"cavalry": ["Cavalry", "မြင်းစစ်သည်"], "cannon": ["Cannon", "အမြှောက်"], "arquebus": ["Gunner", "လောက်လေး"],
	"transport": ["Transport", "သယ်ယူလှေ"], "cannon_boat": ["Gunboat", "အမြှောက်လှေ"],
	"cmd_stop": ["Stop", "ရပ်"], "cmd_patrol": ["Patrol", "ကင်းလှည့်"], "cmd_aggr": ["Attack", "တိုက်ခိုက်"],
	"cmd_def": ["Defend", "ကာကွယ်"], "cmd_hold": ["Hold", "မလှုပ်"], "f_line": ["Line", "တန်း"],
	"f_block": ["Block", "ကွက်"], "f_circle": ["Circle", "ဝိုင်း"], "rally": ["Rally Point", "စုရုံးစခန်း"],
}
const HEADERS := {"palace": ["Royal Palace", "တော်ဝင်နန်းတော်"]}
const ICON_UNITS := ["worker", "spearman", "archer", "cavalry"]


var game: Node
var minimap: Minimap
var blockers: Array[Control] = []

var _res_labels := {}
var _gold_label: Label
var _pop_label: Label
var _info: Label
var _toast_panel: PanelContainer
var _toast: Label
var _toast_tween: Tween
var _loading: ColorRect
var _pause_menu: ColorRect
var _box_draw: Control
var _box := Rect2()
var _box_on := false
var _speed_idx := 0
var _speed_btn: Button
var _pause_btn: Button
var _settings_menu: ColorRect
var _fps_option: OptionButton
var _fps_hint: Label

var _side: PanelContainer
var _toggle: Button
var _side_open := true
var _side_tween: Tween
var _clock_label: Label
var _clock_icon: Control
var _night := false
var _sel_header: Label
var _hp_box: Control
var _hp_bar: ProgressBar
var _hp_fill: StyleBoxFlat
var _hp_label: Label
var _grid_scroll: ScrollContainer
var _grid: GridContainer
var _spacer: Control
var _prod_box: VBoxContainer
var _prod_label: Label
var _prod_bar: ProgressBar
var _group_btns: Array[Button] = []
var _group_down := {}
var _icon_cache := {}


func _init() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	var root := Control.new()
	root.theme = Settings.make_theme()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_box_draw = Control.new()
	_box_draw.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_box_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box_draw.draw.connect(_on_box_draw)
	root.add_child(_box_draw)

	_build_top_left(root)
	_build_title(root)
	_build_side(root)
	_build_info(root)
	_build_toast(root)
	_build_pause(root)
	_build_settings(root)
	_build_loading(root)
	_show_sel_ui(false, "")


# ------------------------------------------------------------------ style helpers
func _glass(alpha: float = 0.5, border_a: float = 0.55) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.04, 0.03, alpha)
	sb.border_color = Color(0.93, 0.75, 0.3, border_a)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


func _glass_panel(parent: Node, alpha: float = 0.5) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _glass(alpha))
	parent.add_child(pc)
	return pc


func _cell_style(col: Color, hover: bool = false) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col.lightened(0.12) if hover else col
	sb.border_color = Color(0.93, 0.75, 0.3, 0.7)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 2
	sb.content_margin_right = 2
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	return sb


func _btn(parent: Node, text: String, cb: Callable, min_size: Vector2 = Vector2(0, 46)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _lang_idx() -> int:
	return 0 if Settings.language == "en" else 1


func _name_of(id: String) -> String:
	if NAMES.has(id):
		return NAMES[id][_lang_idx()]
	return id


func _header_of(id: String) -> String:
	if HEADERS.has(id):
		return HEADERS[id][_lang_idx()]
	return _name_of(id)


func _bar(col: Color, h: float) -> ProgressBar:
	var pb := ProgressBar.new()
	pb.custom_minimum_size = Vector2(0, h)
	pb.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = col
	fill.set_corner_radius_all(3)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0, 0, 0, 0.55)
	back.border_color = Color(0.93, 0.75, 0.3, 0.5)
	back.set_border_width_all(1)
	back.set_corner_radius_all(3)
	pb.add_theme_stylebox_override("fill", fill)
	pb.add_theme_stylebox_override("background", back)
	return pb


# ------------------------------------------------------------------ top-left: resources + menu buttons
func _res_item(parent: Node, key: String, col: Color, value: int) -> void:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	parent.add_child(hb)
	var icon := ColorRect.new()
	icon.color = col
	icon.custom_minimum_size = Vector2(16, 16)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(icon)
	var l := Label.new()
	l.text = str(value)
	hb.add_child(l)
	_res_labels[key] = l


func _build_top_left(root: Control) -> void:
	var pc := _glass_panel(root, 0.45)
	pc.position = Vector2(8, 8)
	blockers.append(pc)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 16)
	pc.add_child(hb)
	_pop_label = Label.new()
	_pop_label.text = "%s 0/50" % Settings.t("pop")
	hb.add_child(_pop_label)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.position = Vector2(8, 62)
	root.add_child(row)
	blockers.append(row)
	_btn(row, Settings.t("menu"), func(): open_pause_menu(), Vector2(82, 40))
	_pause_btn = _btn(row, Settings.t("pause"), _toggle_pause, Vector2(82, 40))
	_speed_btn = _btn(row, "1x", _cycle_speed, Vector2(58, 40))


func _build_title(root: Control) -> void:
	var pc := _glass_panel(root, 0.4)
	pc.anchor_left = 0.5
	pc.anchor_right = 0.5
	pc.offset_left = -140
	pc.offset_right = 140
	pc.offset_top = 8
	pc.offset_bottom = 46
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tl := Label.new()
	tl.text = Settings.t("map_name")
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pc.add_child(tl)


# ------------------------------------------------------------------ right side panel
func _build_side(root: Control) -> void:
	_side = _glass_panel(root, 0.5)
	_side.anchor_left = 1.0
	_side.anchor_right = 1.0
	_side.anchor_top = 0.0
	_side.anchor_bottom = 1.0
	_side.offset_left = -SIDE_W - SIDE_M
	_side.offset_right = -SIDE_M
	_side.offset_top = 8
	_side.offset_bottom = -8
	blockers.append(_side)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	_side.add_child(vb)

	# 1. team
	var team := HBoxContainer.new()
	team.add_theme_constant_override("separation", 8)
	vb.add_child(team)
	var flag := ColorRect.new()
	flag.color = Settings.faction_color()
	flag.custom_minimum_size = Vector2(32, 22)
	flag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	team.add_child(flag)
	var nm := Label.new()
	nm.text = Settings.faction_name()
	nm.add_theme_font_size_override("font_size", 22)
	nm.add_theme_color_override("font_color", Settings.GOLD)
	team.add_child(nm)

	# 2. one-line clock  "06:30:15 AM"
	var clock := HBoxContainer.new()
	clock.add_theme_constant_override("separation", 6)
	vb.add_child(clock)
	_clock_icon = Control.new()
	_clock_icon.custom_minimum_size = Vector2(24, 24)
	_clock_icon.draw.connect(_draw_clock_icon)
	clock.add_child(_clock_icon)
	_clock_label = Label.new()
	_clock_label.text = "00:00:00"
	_clock_label.add_theme_font_size_override("font_size", 19)
	clock.add_child(_clock_label)

	# 3. gold
	var gold := HBoxContainer.new()
	gold.add_theme_constant_override("separation", 6)
	vb.add_child(gold)
	var coin := Control.new()
	coin.custom_minimum_size = Vector2(24, 24)
	coin.draw.connect(func():
		coin.draw_circle(Vector2(12, 12), 10.0, Color(0.7, 0.5, 0.1))
		coin.draw_circle(Vector2(12, 12), 8.0, Color(1.0, 0.82, 0.15))
		coin.draw_arc(Vector2(12, 12), 5.0, 0.4, TAU - 0.4, 14, Color(0.7, 0.5, 0.1), 2.0))
	gold.add_child(coin)
	_gold_label = Label.new()
	_gold_label.text = "600"
	_gold_label.add_theme_font_size_override("font_size", 20)
	_gold_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.3))
	gold.add_child(_gold_label)

	# Settings access is placed beside the minimap on the right-side panel.
	var side_settings := _btn(vb, "⚙  SETTINGS", open_settings_menu, Vector2(0, 38))
	side_settings.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fps_hint = Label.new()
	_fps_hint.text = "FPS LIMIT  •  %d" % Settings.fps
	_fps_hint.add_theme_font_size_override("font_size", 12)
	_fps_hint.add_theme_color_override("font_color", Color(0.75, 0.9, 0.75))
	_fps_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_fps_hint)

	# 4. minimap
	minimap = Minimap.new()
	minimap.custom_minimum_size = Vector2(142, 142)
	minimap.jump_requested.connect(func(p: Vector2): jump_requested.emit(p))
	var mm_frame := PanelContainer.new()
	var fs := _glass(0.0, 0.8)
	fs.content_margin_left = 2
	fs.content_margin_right = 2
	fs.content_margin_top = 2
	fs.content_margin_bottom = 2
	mm_frame.add_theme_stylebox_override("panel", fs)
	mm_frame.add_child(minimap)
	vb.add_child(mm_frame)

	# 5. selection header + health bar
	_sel_header = Label.new()
	_sel_header.add_theme_font_size_override("font_size", 18)
	_sel_header.add_theme_color_override("font_color", Settings.GOLD)
	_sel_header.clip_text = true
	vb.add_child(_sel_header)

	_hp_bar = _bar(Color(0.2, 0.8, 0.25), 20.0)
	_hp_fill = _hp_bar.get_theme_stylebox("fill") as StyleBoxFlat
	_hp_label = Label.new()
	_hp_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hp_label.add_theme_font_size_override("font_size", 13)
	_hp_bar.add_child(_hp_label)
	_hp_box = _hp_bar
	vb.add_child(_hp_bar)

	# 6. command grid (only visible when something is selected)
	_grid_scroll = ScrollContainer.new()
	_grid_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_grid_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(_grid_scroll)
	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 6)
	_grid.add_theme_constant_override("v_separation", 6)
	_grid_scroll.add_child(_grid)

	_spacer = Control.new()
	_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(_spacer)

	# 7. production queue
	_prod_box = VBoxContainer.new()
	_prod_box.add_theme_constant_override("separation", 2)
	vb.add_child(_prod_box)
	_prod_label = Label.new()
	_prod_label.add_theme_font_size_override("font_size", 13)
	_prod_box.add_child(_prod_label)
	_prod_bar = _bar(Color(0.95, 0.75, 0.25), 14.0)
	_prod_box.add_child(_prod_bar)
	_prod_box.visible = false

	# 8. groups 1..6
	var gr := HBoxContainer.new()
	gr.add_theme_constant_override("separation", 3)
	vb.add_child(gr)
	for i in GROUP_COUNT:
		var b := Button.new()
		b.text = str(i + 1)
		b.custom_minimum_size = Vector2(0, 38)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 15)
		b.button_down.connect(_on_group_down.bind(i))
		b.button_up.connect(_on_group_up.bind(i))
		gr.add_child(b)
		_group_btns.append(b)
	var hint := Label.new()
	hint.text = Settings.t("group_hint")
	hint.add_theme_font_size_override("font_size", 11)
	hint.add_theme_color_override("font_color", Color(0.8, 0.7, 0.5, 0.8))
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(hint)

	# show/hide tab on the middle of the panel edge
	_toggle = Button.new()
	_toggle.text = ">"
	_toggle.add_theme_font_size_override("font_size", 22)
	_toggle.anchor_left = 1.0
	_toggle.anchor_right = 1.0
	_toggle.anchor_top = 0.5
	_toggle.anchor_bottom = 0.5
	_toggle.offset_top = -40
	_toggle.offset_bottom = 40
	_toggle.offset_right = -SIDE_W - SIDE_M - 2.0
	_toggle.offset_left = _toggle.offset_right - TOGGLE_W
	_toggle.pressed.connect(_toggle_side)
	root.add_child(_toggle)
	blockers.append(_toggle)


func _show_sel_ui(v: bool, header: String) -> void:
	_sel_header.visible = v
	_sel_header.text = header
	_grid_scroll.visible = v
	_spacer.visible = not v
	_hp_box.visible = false
	_prod_box.visible = false
	if not v:
		_clear_grid()


func _clear_grid() -> void:
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()


func _item_icon(id: String) -> Texture2D:
	if not _icon_cache.has(id):
		_icon_cache[id] = ImageTexture.create_from_image(Art.make_unit(id, Settings.faction_color()))
	return _icon_cache[id]


func _flag_icon() -> Texture2D:
	if not _icon_cache.has("_flag"):
		_icon_cache["_flag"] = ImageTexture.create_from_image(Art.make_flag_icon(Color(0.4, 1.0, 0.4)))
	return _icon_cache["_flag"]


func _make_cell(id: String, tex: Texture2D, col: Color, cb: Callable, cost: String = "") -> void:
	var cell := VBoxContainer.new()
	cell.add_theme_constant_override("separation", 0)
	var b := Button.new()
	b.custom_minimum_size = Vector2(82, 72)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.clip_text = true
	b.add_theme_font_size_override("font_size", 13)
	b.add_theme_stylebox_override("normal", _cell_style(col))
	b.add_theme_stylebox_override("hover", _cell_style(col, true))
	b.add_theme_stylebox_override("pressed", _cell_style(col.darkened(0.3)))
	b.tooltip_text = _name_of(id)
	if tex != null:
		b.icon = tex
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	else:
		b.text = _name_of(id)
	b.pressed.connect(cb)
	cell.add_child(b)
	if cost != "":
		var l := Label.new()
		l.text = cost
		l.add_theme_font_size_override("font_size", 11)
		l.add_theme_color_override("font_color", Color(1.0, 0.85, 0.5))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.add_child(l)
	_grid.add_child(cell)


func _fill_build_grid() -> void:
	_clear_grid()
	for id in BUILDINGS:
		var cost_text := "G %d" % int(EconomyManager.BUILDING_GOLD_COSTS[id]) if EconomyManager.BUILDING_GOLD_COSTS.has(id) else "TBD"
		_make_cell(id, null, Color(0.32, 0.2, 0.1, 0.78), _on_item.bind(id), cost_text)


func _fill_command_grid() -> void:
	_clear_grid()
	for id in COMMANDS:
		if id == "cmd_stop":
			_make_cell(id, null, Color(0.45, 0.08, 0.06, 0.78), func(): stop_requested.emit())
		else:
			_make_cell(id, null, Color(0.3, 0.15, 0.1, 0.78), _on_item.bind(id))


func _fill_palace_grid() -> void:
	_clear_grid()
	# Train a Worker using Gold, then set the rally point.
	_make_cell("worker", _item_icon("worker"), Color(0.45, 0.08, 0.06, 0.78), func(): train_requested.emit("worker"), "G 50")
	_make_cell("rally", _flag_icon(), Color(0.2, 0.3, 0.15, 0.78), func(): rally_requested.emit())


func _on_item(id: String) -> void:
	toast("%s - %s" % [_name_of(id), Settings.t("soon")])


func _toggle_side() -> void:
	_side_open = not _side_open
	if _side_tween != null and _side_tween.is_valid():
		_side_tween.kill()
	_side_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var side_l := -SIDE_W - SIDE_M if _side_open else 12.0
	var side_r := -SIDE_M if _side_open else SIDE_W + 12.0
	var tog_r := -SIDE_W - SIDE_M - 2.0 if _side_open else -2.0
	_side_tween.tween_property(_side, "offset_left", side_l, 0.22)
	_side_tween.tween_property(_side, "offset_right", side_r, 0.22)
	_side_tween.tween_property(_toggle, "offset_right", tog_r, 0.22)
	_side_tween.tween_property(_toggle, "offset_left", tog_r - TOGGLE_W, 0.22)
	_toggle.text = ">" if _side_open else "<"


func _on_group_down(i: int) -> void:
	_group_down[i] = Time.get_ticks_msec()


func _on_group_up(i: int) -> void:
	var start: int = _group_down.get(i, Time.get_ticks_msec())
	if Time.get_ticks_msec() - start >= HOLD_MS:
		group_assign.emit(i)
	else:
		group_select.emit(i)


func set_group_count(i: int, n: int) -> void:
	if i < 0 or i >= _group_btns.size():
		return
	var b := _group_btns[i]
	b.text = str(i + 1) if n <= 0 else "%d\n(%d)" % [i + 1, n]


func _draw_clock_icon() -> void:
	var c := Vector2(12, 12)
	if _night:
		_clock_icon.draw_circle(c, 9.0, Color(0.85, 0.88, 1.0))
		_clock_icon.draw_circle(c + Vector2(4, -3), 8.0, Color(0.1, 0.07, 0.07))
	else:
		_clock_icon.draw_circle(c, 6.0, Color(1.0, 0.85, 0.25))
		for k in 8:
			var a := TAU * float(k) / 8.0
			_clock_icon.draw_line(c + Vector2(cos(a), sin(a)) * 8.0, c + Vector2(cos(a), sin(a)) * 11.0, Color(1.0, 0.85, 0.25), 2.0)


## Elapsed real-world session time, independent of game speed.
func update_clock(elapsed_seconds: float, night: bool) -> void:
	var total := maxi(0, int(elapsed_seconds))
	var hours := total / 3600
	var minutes := (total / 60) % 60
	var seconds := total % 60
	_clock_label.text = "%02d:%02d:%02d" % [hours, minutes, seconds]
	if night != _night:
		_night = night
		_clock_icon.queue_redraw()


# ------------------------------------------------------------------ bottom-left info
func _build_info(root: Control) -> void:
	var pc := _glass_panel(root, 0.5)
	pc.anchor_left = 0.0
	pc.anchor_right = 0.0
	pc.anchor_top = 1.0
	pc.anchor_bottom = 1.0
	pc.offset_left = 8
	pc.offset_right = 330
	pc.offset_top = -104
	pc.offset_bottom = -8
	blockers.append(pc)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	pc.add_child(vb)
	_info = Label.new()
	_info.text = Settings.t("nothing")
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.custom_minimum_size = Vector2(300, 0)
	vb.add_child(_info)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	vb.add_child(hb)
	_btn(hb, Settings.t("stop"), func(): stop_requested.emit(), Vector2(68, 36))
	_btn(hb, Settings.t("deselect"), func(): deselect_requested.emit(), Vector2(92, 36))
	_btn(hb, Settings.t("units"), func(): select_all_requested.emit(), Vector2(108, 36))


func _build_toast(root: Control) -> void:
	_toast_panel = PanelContainer.new()
	_toast_panel.anchor_left = 0.5
	_toast_panel.anchor_right = 0.5
	_toast_panel.offset_left = -220
	_toast_panel.offset_right = 220
	_toast_panel.offset_top = 56
	_toast_panel.offset_bottom = 106
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.visible = false
	root.add_child(_toast_panel)
	_toast = Label.new()
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_panel.add_child(_toast)


func _build_pause(root: Control) -> void:
	_pause_menu = ColorRect.new()
	_pause_menu.color = Color(0, 0, 0, 0.6)
	_pause_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_menu.mouse_filter = Control.MOUSE_FILTER_STOP
	_pause_menu.visible = false
	root.add_child(_pause_menu)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_menu.add_child(center)
	var pc := PanelContainer.new()
	center.add_child(pc)
	var vb := VBoxContainer.new()
	vb.custom_minimum_size = Vector2(320, 0)
	vb.add_theme_constant_override("separation", 12)
	pc.add_child(vb)
	var l := Label.new()
	l.text = Settings.t("paused")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 30)
	l.add_theme_color_override("font_color", Settings.GOLD)
	vb.add_child(l)
	_btn(vb, Settings.t("resume"), close_pause_menu, Vector2(0, 54))
	_btn(vb, Settings.t("quit"), func(): quit_requested.emit(), Vector2(0, 54))


func _build_settings(root: Control) -> void:
	_settings_menu = ColorRect.new()
	_settings_menu.color = Color(0, 0, 0, 0.68)
	_settings_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_settings_menu.mouse_filter = Control.MOUSE_FILTER_STOP
	_settings_menu.visible = false
	root.add_child(_settings_menu)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_settings_menu.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(340, 0)
	center.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)
	var title := Label.new()
	title.text = "GAME SETTINGS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 25)
	title.add_theme_color_override("font_color", Settings.GOLD)
	vb.add_child(title)
	_add_volume_row(vb, "Background Songs", true)
	_add_volume_row(vb, "In-game Voices", false)

	var fps_row := HBoxContainer.new()
	vb.add_child(fps_row)
	var fps_label := Label.new()
	fps_label.text = "Frame Rate"
	fps_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fps_row.add_child(fps_label)
	_fps_option = OptionButton.new()
	_fps_option.add_item("30 FPS", 30)
	_fps_option.add_item("60 FPS", 60)
	_fps_option.select(0 if Settings.fps == 30 else 1)
	_fps_option.item_selected.connect(func(index: int):
		Settings.fps = 30 if index == 0 else 60
		Settings.apply()
		Settings.save()
		if _fps_hint != null:
			_fps_hint.text = "FPS LIMIT  •  %d" % Settings.fps)
	fps_row.add_child(_fps_option)

	var speed_row := HBoxContainer.new()
	vb.add_child(speed_row)
	var speed_label := Label.new()
	speed_label.text = "Game Speed"
	speed_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	speed_row.add_child(speed_label)
	var speed_opt := OptionButton.new()
	for speed in [1, 2, 3]:
		speed_opt.add_item("%d x" % speed, speed)
	speed_opt.select(_speed_idx)
	speed_opt.item_selected.connect(func(index: int): _set_speed(index))
	speed_row.add_child(speed_opt)

	var save_cb := func() -> void:
		save_requested.emit()
		_settings_menu.visible = false
		get_tree().paused = false
	_btn(vb, "Save Game Play", save_cb, Vector2(0, 48))
	var exit_cb := func() -> void:
		_settings_menu.visible = false
		quit_requested.emit()
	_btn(vb, "Exit", exit_cb, Vector2(0, 48))
	_btn(vb, "Close", close_settings_menu, Vector2(0, 42))


func _add_volume_row(parent: VBoxContainer, label_text: String, is_music: bool) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	var label := Label.new()
	label.text = label_text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var minus := Button.new()
	minus.text = "−"
	minus.custom_minimum_size = Vector2(42, 38)
	row.add_child(minus)
	var value := Label.new()
	value.custom_minimum_size = Vector2(48, 0)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(value)
	var plus := Button.new()
	plus.text = "+"
	plus.custom_minimum_size = Vector2(42, 38)
	row.add_child(plus)
	var get_value := func() -> float:
		return Settings.music_vol if is_music else Settings.voice_vol
	var set_value := func(v: float) -> void:
		if is_music:
			Settings.music_vol = clampf(v, 0.0, 1.0)
		else:
			Settings.voice_vol = clampf(v, 0.0, 1.0)
		Settings.apply()
		Settings.save()
		value.text = "%d%%" % roundi(get_value.call() * 100.0)
	minus.pressed.connect(func(): set_value.call(get_value.call() - 0.1))
	plus.pressed.connect(func(): set_value.call(get_value.call() + 0.1))
	value.text = "%d%%" % roundi(get_value.call() * 100.0)


func open_settings_menu() -> void:
	_settings_menu.visible = true
	get_tree().paused = true


func close_settings_menu() -> void:
	_settings_menu.visible = false
	get_tree().paused = false


func _set_speed(index: int) -> void:
	_speed_idx = clampi(index, 0, 2)
	Engine.time_scale = float(_speed_idx + 1)
	_speed_btn.text = "%dx" % (_speed_idx + 1)


func _build_loading(root: Control) -> void:
	_loading = ColorRect.new()
	_loading.color = Color(0.06, 0.02, 0.02, 1.0)
	_loading.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_loading.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(_loading)
	var l := Label.new()
	l.text = Settings.t("loading")
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 28)
	l.add_theme_color_override("font_color", Settings.GOLD)
	_loading.add_child(l)


# ------------------------------------------------------------------ public API
func setup(game_node: Node, minimap_tex: Texture2D) -> void:
	game = game_node
	minimap.game = game_node
	minimap.tex = minimap_tex
	update_selection([])
	update_pop()


func set_gold(amount: int) -> void:
	if is_instance_valid(_gold_label):
		_gold_label.text = str(maxi(0, amount))


func set_resources(r: Dictionary) -> void:
	# Backward-compatible bridge; Gold is the only active resource.
	set_gold(int(r.get("gold", 0)))


func show_loading(v: bool) -> void:
	_loading.visible = v


func blocks(pos: Vector2) -> bool:
	if _loading.visible or _pause_menu.visible or _settings_menu.visible:
		return true
	for c in blockers:
		if c.visible and c.get_global_rect().has_point(pos):
			return true
	return false


func set_box(r: Rect2, on: bool) -> void:
	_box = r
	_box_on = on
	_box_draw.queue_redraw()


func _on_box_draw() -> void:
	if not _box_on:
		return
	_box_draw.draw_rect(_box, Color(0.3, 1.0, 0.3, 0.14), true)
	_box_draw.draw_rect(_box, Color(0.4, 1.0, 0.4, 0.9), false, 2.0)


func toast(text: String) -> void:
	_toast.text = text
	_toast_panel.visible = true
	_toast_panel.modulate.a = 1.0
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(1.8)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.5)
	_toast_tween.tween_callback(func(): _toast_panel.visible = false)


## sel = selected units, bld = selected building (or null)
func update_selection(sel: Array, bld: Building = null) -> void:
	if bld != null:
		_info.text = _header_of(bld.kind)
		_show_sel_ui(true, _header_of(bld.kind))
		_hp_box.visible = true
		set_building_hp(bld)
		_fill_palace_grid()
		return
	if sel.is_empty():
		_info.text = Settings.t("nothing")
		_show_sel_ui(false, "")
		return
	var counts := {}
	var all_workers := true
	for u in sel:
		counts[u.kind] = int(counts.get(u.kind, 0)) + 1
		if u.kind != "worker":
			all_workers = false
	var parts: Array[String] = []
	for k in counts:
		parts.append("%s x%d" % [_name_of(k), counts[k]])
	_info.text = "%s: %d\n%s" % [Settings.t("selected"), sel.size(), ", ".join(parts)]
	_show_sel_ui(true, ", ".join(parts))
	if all_workers:
		_fill_build_grid()
	else:
		_fill_command_grid()


func set_building_hp(b: Building) -> void:
	_hp_bar.max_value = b.max_hp
	_hp_bar.value = b.hp
	_hp_label.text = "%d / %d" % [int(b.hp), int(b.max_hp)]
	var f := b.hp / b.max_hp
	_hp_fill.bg_color = Color(0.2, 0.8, 0.25) if f > 0.6 else (Color(0.9, 0.75, 0.15) if f > 0.3 else Color(0.85, 0.2, 0.15))


func set_production(text: String, frac: float) -> void:
	if text == "":
		_prod_box.visible = false
		return
	_prod_box.visible = true
	_prod_label.text = text
	_prod_bar.max_value = 1.0
	_prod_bar.value = frac


func update_pop() -> void:
	if game == null:
		return
	_pop_label.text = "%s %d/%d" % [Settings.t("pop"), game.pop_used(), game.pop_cap]


func open_pause_menu() -> void:
	_pause_menu.visible = true
	get_tree().paused = true


func close_pause_menu() -> void:
	_pause_menu.visible = false
	get_tree().paused = false
	_pause_btn.text = Settings.t("pause")


func _toggle_pause() -> void:
	var p := not get_tree().paused
	get_tree().paused = p
	_pause_btn.text = Settings.t("resume") if p else Settings.t("pause")
	if p:
		toast(Settings.t("paused"))


func _cycle_speed() -> void:
	_set_speed((_speed_idx + 1) % 3)



