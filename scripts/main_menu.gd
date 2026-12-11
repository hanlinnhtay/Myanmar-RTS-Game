extends Control
## Main menu: Single Player (Start Game), Multiplayer (placeholder), Settings, Mods, About.

var _box: VBoxContainer
var _status: Label
var _state := "main"


func _ready() -> void:
	theme = Settings.make_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_frame()
	_show_main()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and _state != "main":
		_show_main()


func _build_frame() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.06, 0.02, 0.02)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for s in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + s, 18)
	add_child(margin)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 14)
	margin.add_child(hb)

	var left := PanelContainer.new()
	left.custom_minimum_size = Vector2(430, 0)
	hb.add_child(left)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	_box = VBoxContainer.new()
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.add_theme_constant_override("separation", 10)
	scroll.add_child(_box)

	var art := Control.new()
	art.set_script(preload("res://scripts/menu_art.gd"))
	art.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	art.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hb.add_child(art)


# ------------------------------------------------------------------ helpers
func _clear() -> void:
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()


func _label(text: String, size: int = 20, col: Color = Color(1.0, 0.93, 0.75), center: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if center:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(l)
	return l


func _btn(text: String, cb: Callable, min_h: float = 56.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, min_h)
	b.pressed.connect(cb)
	_box.add_child(b)
	return b


func _title() -> void:
	_label("BURMA", 62, Settings.GOLD, true)
	_label("- LAST KINGS -", 28, Settings.CREAM, true)
	_box.add_child(HSeparator.new())
	_label(Settings.t("tagline"), 16, Color(0.85, 0.75, 0.55), true)


func _footer() -> void:
	_status = _label("", 16, Color(1.0, 0.8, 0.4), true)
	_label("BURMA: LAST KINGS  -  PROTOTYPE v0.3.1", 13, Color(0.7, 0.6, 0.4), true)


func _say(text: String) -> void:
	if is_instance_valid(_status):
		_status.text = text


func _row(label_text: String) -> HBoxContainer:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	_box.add_child(hb)
	var l := Label.new()
	l.text = label_text
	l.custom_minimum_size = Vector2(150, 0)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hb.add_child(l)
	return hb


# ------------------------------------------------------------------ screens
func _show_main() -> void:
	_clear()
	_state = "main"
	_title()
	_btn(Settings.t("single"), _show_single)
	_btn(Settings.t("multi"), func(): _say(Settings.t("coming")))
	_btn(Settings.t("settings"), _show_settings)
	_btn(Settings.t("mods"), _show_mods)
	_btn(Settings.t("about"), _show_about)
	_footer()


func _show_single() -> void:
	_clear()
	_state = "single"
	_title()
	_label(Settings.t("single"), 24, Settings.GOLD, true)
	var hb := _row(Settings.t("faction"))
	var opt := OptionButton.new()
	opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var names: Array = Settings.FACTION_NAMES[Settings.language]
	for i in names.size():
		opt.add_item(names[i], i)
	opt.select(Settings.faction)
	opt.item_selected.connect(func(i: int):
		Settings.faction = i
		Settings.save())
	hb.add_child(opt)
	_label(Settings.t("map_info"), 17)
	_btn(Settings.t("start"), _start_game, 64.0)
	_btn(Settings.t("back"), _show_main)
	_footer()


func _show_settings() -> void:
	_clear()
	_state = "settings"
	_label(Settings.t("settings"), 34, Settings.GOLD, true)

	var hb := _row(Settings.t("language"))
	var lang := OptionButton.new()
	lang.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lang.add_item("English", 0)
	lang.add_item("မြန်မာ", 1)
	lang.select(0 if Settings.language == "en" else 1)
	lang.item_selected.connect(func(i: int):
		Settings.language = "en" if i == 0 else "my"
		Settings.save()
		call_deferred("_show_settings"))
	hb.add_child(lang)

	var hb2 := _row(Settings.t("fps"))
	var fps := OptionButton.new()
	fps.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fps.add_item("30 FPS", 30)
	fps.add_item("60 FPS", 60)
	fps.select(0 if Settings.fps == 30 else 1)
	fps.item_selected.connect(func(i: int):
		Settings.fps = 30 if i == 0 else 60
		Settings.apply()
		Settings.save())
	hb2.add_child(fps)

	var hb3 := _row(Settings.t("music"))
	var cb := CheckButton.new()
	cb.button_pressed = Settings.music_on
	cb.toggled.connect(func(v: bool):
		Settings.music_on = v
		Settings.apply()
		Settings.save())
	hb3.add_child(cb)

	_slider(Settings.t("master"), Settings.master_vol, func(v: float): Settings.master_vol = v)
	_slider(Settings.t("music_vol"), Settings.music_vol, func(v: float): Settings.music_vol = v)
	_slider(Settings.t("sfx"), Settings.sfx_vol, func(v: float): Settings.sfx_vol = v)

	_btn(Settings.t("back"), _show_main)
	_footer()


func _slider(text: String, value: float, setter: Callable) -> void:
	var hb := _row(text)
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = value
	s.custom_minimum_size = Vector2(140, 32)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.value_changed.connect(func(v: float):
		setter.call(v)
		Settings.apply()
		Settings.save())
	hb.add_child(s)


func _show_mods() -> void:
	_clear()
	_state = "mods"
	_label(Settings.t("mods"), 34, Settings.GOLD, true)
	var dir_path := "user://mods"
	DirAccess.make_dir_recursive_absolute(dir_path)
	var d := DirAccess.open(dir_path)
	var found := 0
	if d != null:
		for sub in d.get_directories():
			_label("- " + sub, 20)
			found += 1
	if found == 0:
		_label(Settings.t("mods_empty"), 20)
	_label(Settings.t("mods_hint"), 16, Color(0.85, 0.75, 0.55))
	_label(ProjectSettings.globalize_path(dir_path), 14, Color(0.7, 0.8, 1.0))
	_btn(Settings.t("back"), _show_main)
	_footer()


func _show_about() -> void:
	_clear()
	_state = "about"
	_label(Settings.t("about"), 34, Settings.GOLD, true)
	_label(Settings.t("about_text"), 20)
	_btn(Settings.t("back"), _show_main)
	_footer()


func _start_game() -> void:
	get_tree().change_scene_to_file("res://scenes/game.tscn")
