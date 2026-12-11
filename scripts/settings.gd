extends Node
## Autoload "Settings": language, FPS, audio, theme, translations.

const CFG_PATH := "user://settings.cfg"
const GOLD := Color(0.93, 0.75, 0.3)
const CREAM := Color(1.0, 0.93, 0.75)

const FACTION_NAMES := {
	"en": ["Burma", "Japan", "Rome"],
	"my": ["ဗမာ", "ဂျပန်", "ရောမ"],
}
const FACTION_COLORS := [Color(0.82, 0.14, 0.1), Color(0.92, 0.92, 0.92), Color(0.7, 0.1, 0.25)]

const STR := {
	"single": {"en": "SINGLE PLAYER", "my": "တစ်ဦးတည်းကစားမည်"},
	"multi": {"en": "MULTIPLAYER", "my": "အွန်လိုင်းကစားမည်"},
	"settings": {"en": "SETTINGS", "my": "ဆက်တင်များ"},
	"mods": {"en": "MODS", "my": "မော့ဒ်များ"},
	"about": {"en": "ABOUT", "my": "ဂိမ်းအကြောင်း"},
	"back": {"en": "BACK", "my": "နောက်သို့"},
	"start": {"en": "START GAME", "my": "ပွဲစတင်မည်"},
	"tagline": {"en": "Build your palace, raise your army, forge a legend.", "my": "နန်းတော်တည်ဆောက်၊ တပ်ဖွဲ့စည်း၊ ဒဏ္ဍာရီဖန်တီးပါ။"},
	"faction": {"en": "Kingdom", "my": "နိုင်ငံ"},
	"map_info": {"en": "Map: Green Valley (192x192) - 1 vs 1", "my": "မြေပုံ - စိမ်းလန်းချိုင့်ဝှမ်း (၁၉၂×၁၉၂) ၁ ဆန့် ၁"},
	"map_name": {"en": "Skirmish - Green Valley", "my": "ပွဲစဉ် - စိမ်းလန်းချိုင့်ဝှမ်း"},
	"language": {"en": "Language", "my": "ဘာသာစကား"},
	"fps": {"en": "Frame rate", "my": "FPS"},
	"music": {"en": "Theme music", "my": "ဂီတ"},
	"master": {"en": "Master volume", "my": "အသံအားလုံး"},
	"music_vol": {"en": "Music volume", "my": "ဂီတအသံ"},
	"sfx": {"en": "Effects volume", "my": "အသံထူးအတိုးအကျယ်"},
	"loading": {"en": "Generating map...", "my": "မြေပုံဖန်တီးနေသည်..."},
	"pop": {"en": "Pop", "my": "လူဦးရေ"},
	"nothing": {"en": "Nothing selected", "my": "ဘာမှမရွေးရသေးပါ"},
	"selected": {"en": "Selected", "my": "ရွေးထားသည်"},
	"stop": {"en": "Stop", "my": "ရပ်"},
	"deselect": {"en": "Deselect", "my": "ပယ်ဖျက်"},
	"buildings": {"en": "Buildings", "my": "အဆောက်အအုံ"},
	"units": {"en": "All units", "my": "တပ်သားအားလုံး"},
	"resources": {"en": "Resources", "my": "အရင်းအမြစ်"},
	"soon": {"en": "Coming in the next milestone", "my": "နောက်အဆင့်တွင် ထည့်သွင်းမည်"},
	"resume": {"en": "RESUME", "my": "ဆက်ကစားမည်"},
	"paused": {"en": "Paused", "my": "ခေတ္တရပ်ထားသည်"},
	"menu": {"en": "Menu", "my": "မီနူး"},
	"quit": {"en": "MAIN MENU", "my": "မူလစာမျက်နှာသို့"},
	"pause": {"en": "Pause", "my": "ရပ်"},
	"mods_empty": {"en": "No mods installed yet.", "my": "မော့ဒ်မရှိသေးပါ။"},
	"mods_hint": {"en": "Put mod folders (mod.json + assets) here:", "my": "မော့ဒ်ဖိုလ်ဒါများကို ဤနေရာတွင် ထည့်ပါ -"},
	"about_text": {"en": "Burma: Last Kings - ancient-age mobile RTS prototype built with Godot 4.", "my": "Burma: Last Kings - Godot 4 ဖြင့်ရေးသားထားသော ရှေးခေတ် RTS ပရိုတိုတိုက်ပ်။"},
	"coming": {"en": "Coming soon", "my": "မကြာမီလာမည်"},
	"worker": {"en": "Worker", "my": "အလုပ်သမား"},
	"spearman": {"en": "Spearman", "my": "လှံစစ်သည်"},
	"archer": {"en": "Archer", "my": "လေးစစ်သည်"},
	"cavalry": {"en": "Cavalry", "my": "မြင်းစစ်သည်"},
	"day_label": {"en": "Day", "my": "ရက်"},
	"daytime": {"en": "Day", "my": "နေ့"},
	"nighttime": {"en": "Night", "my": "ည"},
	"tab_units": {"en": "Units", "my": "တပ်ဖွဲ့"},
	"group_hint": {"en": "Tap = select group, hold = save selection", "my": "နှိပ် = အုပ်စုရွေး၊ ဖိထား = ရွေးထားသည်ကို သိမ်း"},
	"group_set": {"en": "Group saved", "my": "အုပ်စုသိမ်းပြီး"},
	"group_empty": {"en": "Group is empty", "my": "အုပ်စုထဲတွင် မရှိပါ"},
	"no_res": {"en": "Not enough resources", "my": "အရင်းအမြစ် မလုံလောက်ပါ"},
	"pop_full": {"en": "Population limit reached", "my": "လူဦးရေ ပြည့်နေပြီ"},
	"queue_full": {"en": "Queue is full", "my": "တန်းစီ ပြည့်နေပြီ"},
	"rally_hint": {"en": "Tap the map to set the rally point", "my": "စုရုံးစခန်းသတ်မှတ်ရန် မြေပုံပေါ်တွင် နှိပ်ပါ"},
	"rally_set": {"en": "Rally point set", "my": "စုရုံးစခန်း သတ်မှတ်ပြီး"},
	"training": {"en": "Training", "my": "ထုတ်လုပ်နေသည်"},
	"no_path": {"en": "Warning: start areas are not connected", "my": "သတိ - စခန်းနှစ်ခုကြား လမ်းမဆက်ပါ"},
}

var language := "en"
var fps := 30
var music_on := true
var master_vol := 0.8
var music_vol := 0.7
var sfx_vol := 0.8
var voice_vol := 0.8
var faction := 0
var map_seed := 20260101

var _player: AudioStreamPlayer
var _voice_player: AudioStreamPlayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_settings()
	_setup_font()
	_setup_music()
	_setup_voice_bus()
	apply()


func t(key: String) -> String:
	if STR.has(key):
		var d: Dictionary = STR[key]
		if d.has(language):
			return d[language]
		return d["en"]
	return key


func faction_name(i: int = -1) -> String:
	if i < 0:
		i = faction
	return FACTION_NAMES[language][i]


func faction_color(i: int = -1) -> Color:
	if i < 0:
		i = faction
	return FACTION_COLORS[i]


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(CFG_PATH) != OK:
		return
	language = cfg.get_value("main", "language", language)
	fps = cfg.get_value("main", "fps", fps)
	music_on = cfg.get_value("main", "music_on", music_on)
	master_vol = cfg.get_value("main", "master_vol", master_vol)
	music_vol = cfg.get_value("main", "music_vol", music_vol)
	sfx_vol = cfg.get_value("main", "sfx_vol", sfx_vol)
	voice_vol = cfg.get_value("main", "voice_vol", voice_vol)
	faction = cfg.get_value("main", "faction", faction)


func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("main", "language", language)
	cfg.set_value("main", "fps", fps)
	cfg.set_value("main", "music_on", music_on)
	cfg.set_value("main", "master_vol", master_vol)
	cfg.set_value("main", "music_vol", music_vol)
	cfg.set_value("main", "sfx_vol", sfx_vol)
	cfg.set_value("main", "voice_vol", voice_vol)
	cfg.set_value("main", "faction", faction)
	cfg.save(CFG_PATH)


func apply() -> void:
	Engine.max_fps = fps
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(master_vol, 0.0001)))
	if AudioServer.get_bus_index("Voices") >= 0:
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Voices"), linear_to_db(maxf(voice_vol, 0.0001)))
	if _player != null:
		_player.volume_db = linear_to_db(maxf(music_vol, 0.0001))
		if music_on and _player.stream != null:
			if not _player.playing:
				_player.play()
		else:
			_player.stop()


func _setup_music() -> void:
	_player = AudioStreamPlayer.new()
	add_child(_player)
	# Drop your theme song at res://audio/theme.ogg
	if ResourceLoader.exists("res://audio/theme.ogg"):
		var s = load("res://audio/theme.ogg")
		if s != null and "loop" in s:
			s.loop = true
		_player.stream = s


func _setup_voice_bus() -> void:
	var bus_index := AudioServer.get_bus_index("Voices")
	if bus_index < 0:
		bus_index = AudioServer.bus_count
		AudioServer.add_bus(bus_index)
		AudioServer.set_bus_name(bus_index, "Voices")
		AudioServer.set_bus_send(bus_index, "Master")
	_voice_player = AudioStreamPlayer.new()
	_voice_player.bus = "Voices"
	add_child(_voice_player)


func play_voice(stream: AudioStream) -> void:
	if stream == null or _voice_player == null:
		return
	_voice_player.stream = stream
	_voice_player.play()


func _setup_font() -> void:
	# Myanmar glyph fallback. Best: put a font at res://fonts/myanmar.ttf
	var fb: Array[Font] = []
	if ResourceLoader.exists("res://fonts/myanmar.ttf"):
		var f = load("res://fonts/myanmar.ttf")
		if f is Font:
			fb.append(f)
	var sys := SystemFont.new()
	sys.font_names = PackedStringArray(["Noto Sans Myanmar", "Noto Sans Myanmar UI", "Padauk", "Myanmar Text", "Myanmar3"])
	fb.append(sys)
	var base: Font = ThemeDB.fallback_font
	if base != null:
		base.fallbacks = fb


func _box(bg: Color, border: Color, bw: int = 2, radius: int = 6, margin: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = margin
	sb.content_margin_right = margin
	sb.content_margin_top = margin
	sb.content_margin_bottom = margin
	return sb


func make_theme() -> Theme:
	var th := Theme.new()
	th.set_default_font_size(20)
	var dim := Color(0.6, 0.45, 0.2)
	for type_name in ["Button", "OptionButton", "CheckButton"]:
		th.set_stylebox("normal", type_name, _box(Color(0.52, 0.07, 0.05), dim))
		th.set_stylebox("hover", type_name, _box(Color(0.68, 0.1, 0.07), GOLD))
		th.set_stylebox("pressed", type_name, _box(Color(0.35, 0.04, 0.03), GOLD))
		th.set_stylebox("disabled", type_name, _box(Color(0.25, 0.1, 0.1), dim))
		th.set_stylebox("focus", type_name, StyleBoxEmpty.new())
		th.set_color("font_color", type_name, CREAM)
		th.set_color("font_hover_color", type_name, Color.WHITE)
		th.set_color("font_pressed_color", type_name, GOLD)
		th.set_color("font_focus_color", type_name, CREAM)
	th.set_stylebox("panel", "PanelContainer", _box(Color(0.14, 0.05, 0.04, 0.94), GOLD, 2, 8, 10))
	th.set_color("font_color", "Label", CREAM)
	th.set_color("font_color", "CheckButton", CREAM)
	return th
