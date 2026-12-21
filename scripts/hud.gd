extends CanvasLayer
## HUD: inventory, nest %, happiness, influence, scent status, objectives, prompts.
## Built in code with rounded pastel panels. Receives a plain Dictionary each frame.

const Config = preload("res://scripts/config.gd")
const INV_ICONS = [
	["wood", preload("res://assets/items/icon_logs_small.png")],
	["grass", preload("res://assets/items/icon_grass_small.png")],
	["leaves", preload("res://assets/items/icon_leaf_small.png")],
	["crops", preload("res://assets/items/icon_sprout_small.png")],
]

signal trade_requested(index: int)
signal trade_closed
signal scout_choice(id: String)

var scout_panel: PanelContainer
var scout_header: Label
var scout_stats: Label
var scout_line: Label
var scout_options: HBoxContainer
var scout_option_ids: Array = []

var trade_panel: PanelContainer
var trade_buttons: Array = []
var trade_offers: Array = []
var inv_labels := {}
var mat_label: Label
var nest_bar: ProgressBar
var nest_value: Label
var happy_bar: ProgressBar
var happy_value: Label
var influence_label: Label
var status_label: Label
var obj_label: Label
var prompt_label: Label
var toast_label: Label
var toast_panel: PanelContainer
var banner: PanelContainer
var toast_time := 0.0

func _ready() -> void:
	_build()

func _style(bg: Color, border: Color = Color("a18aca")) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(16)
	sb.set_content_margin_all(10)
	sb.set_border_width_all(2)
	sb.border_color = border
	return sb

func _panel(pos: Vector2, min_w: float) -> PanelContainer:
	var p := PanelContainer.new()
	p.position = pos
	p.custom_minimum_size = Vector2(min_w, 0)
	p.add_theme_stylebox_override("panel", _style(Color(1.0, 0.97, 0.98, 0.94)))
	add_child(p)
	return p

func _label(text: String, size: int = 15) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Config.COL_TEXT)
	return l

func _wrap(l: Label, width: float) -> Label:
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(width, 0)
	return l

func _bar(fill: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.min_value = 0.0
	b.max_value = 100.0
	b.show_percentage = false
	b.custom_minimum_size = Vector2(130, 16)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("eadbe6")
	bg.set_corner_radius_all(8)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill
	fg.set_corner_radius_all(8)
	b.add_theme_stylebox_override("background", bg)
	b.add_theme_stylebox_override("fill", fg)
	return b

func _build() -> void:
	# Top bar
	var top := _panel(Vector2(12, 8), 780)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	top.add_child(vb)
	var inv_row := HBoxContainer.new()
	inv_row.add_theme_constant_override("separation", 6)
	vb.add_child(inv_row)
	for e in INV_ICONS:
		var icon := TextureRect.new()
		icon.texture = e[1]
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(32, 32)
		inv_row.add_child(icon)
		var count := _label("0", 16)
		count.custom_minimum_size = Vector2(44, 0)
		inv_row.add_child(count)
		inv_labels[e[0]] = count
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	vb.add_child(row)
	row.add_child(_label("Nest"))
	nest_bar = _bar(Config.COL_PINK)
	row.add_child(nest_bar)
	nest_value = _label("0%")
	nest_value.custom_minimum_size = Vector2(40, 0)
	row.add_child(nest_value)
	row.add_child(_label("Happiness"))
	happy_bar = _bar(Config.COL_MINT)
	row.add_child(happy_bar)
	happy_value = _label("0%")
	happy_value.custom_minimum_size = Vector2(40, 0)
	row.add_child(happy_value)
	influence_label = _label("")
	row.add_child(influence_label)
	status_label = _label("", 14)
	vb.add_child(status_label)

	# Objectives
	var obj := _panel(Vector2(824, 124), 304)
	var ovb := VBoxContainer.new()
	obj.add_child(ovb)
	ovb.add_child(_label("Objectives", 18))
	obj_label = _wrap(_label(""), 280)
	ovb.add_child(obj_label)
	ovb.add_child(_label("Nest materials (delivered)", 18))
	mat_label = _wrap(_label(""), 280)
	ovb.add_child(mat_label)

	# Controls
	var ctl := _panel(Vector2(824, 412), 304)
	ctl.add_child(_wrap(_label("WASD / Arrows: move\nE: interact (gather, plant, harvest, deposit, mark)\nQ: toggle scent (once unlocked)\nR: restart", 14), 280))

	# Toast
	toast_panel = _panel(Vector2(824, 540), 304)
	toast_label = _wrap(_label(""), 280)
	toast_panel.add_child(toast_label)
	toast_panel.visible = false

	# Floating prompt near the player
	prompt_label = _label("", 15)
	prompt_label.add_theme_color_override("font_outline_color", Color.WHITE)
	prompt_label.add_theme_constant_override("outline_size", 8)
	add_child(prompt_label)

	# Trade menu (opened at the trader)
	trade_panel = PanelContainer.new()
	trade_panel.position = Vector2(150, 190)
	trade_panel.custom_minimum_size = Vector2(400, 0)
	trade_panel.add_theme_stylebox_override("panel", _style(Color(1.0, 0.97, 0.98, 0.98), Color("6fbf8f")))
	var tvb := VBoxContainer.new()
	tvb.add_theme_constant_override("separation", 8)
	trade_panel.add_child(tvb)
	tvb.add_child(_label("Trader: \"What have you got for me?\"", 18))
	tvb.add_child(_wrap(_label("Pick a swap (click or press 1 / 2). E or Esc to leave. Trade rates are provisional.", 13), 380))
	var tbox := VBoxContainer.new()
	tbox.name = "Offers"
	tbox.add_theme_constant_override("separation", 6)
	tvb.add_child(tbox)
	var close_btn := Button.new()
	close_btn.text = "Leave shop (E)"
	_style_button(close_btn)
	close_btn.pressed.connect(func(): trade_closed.emit())
	tvb.add_child(close_btn)
	trade_panel.visible = false
	add_child(trade_panel)

	# Scout conversation panel
	scout_panel = PanelContainer.new()
	scout_panel.position = Vector2(24, 452)
	scout_panel.custom_minimum_size = Vector2(788, 0)
	scout_panel.add_theme_stylebox_override("panel", _style(Color(1.0, 0.97, 0.98, 0.97), Color("a18aca")))
	var svb := VBoxContainer.new()
	svb.add_theme_constant_override("separation", 6)
	scout_panel.add_child(svb)
	scout_header = _label("", 18)
	svb.add_child(scout_header)
	scout_stats = _label("", 13)
	svb.add_child(scout_stats)
	scout_line = _wrap(_label("", 16), 760)
	svb.add_child(scout_line)
	scout_options = HBoxContainer.new()
	scout_options.add_theme_constant_override("separation", 8)
	svb.add_child(scout_options)
	scout_panel.visible = false
	add_child(scout_panel)

	# Success banner
	banner = PanelContainer.new()
	banner.position = Vector2(150, 250)
	banner.custom_minimum_size = Vector2(500, 0)
	banner.add_theme_stylebox_override("panel", _style(Color(0.88, 0.97, 0.92, 0.97), Color("6fbf8f")))
	var bvb := VBoxContainer.new()
	banner.add_child(bvb)
	var title := _label("Your nest is home. All objectives complete!", 24)
	bvb.add_child(_wrap(title, 470))
	bvb.add_child(_wrap(_label("A gentle first chapter finished. Press R to play again.", 16), 470))
	banner.visible = false
	add_child(banner)

func show_trade(offers: Array) -> void:
	trade_offers = offers
	var box: VBoxContainer = trade_panel.find_child("Offers", true, false)
	for c in box.get_children():
		c.queue_free()
	trade_buttons.clear()
	for i in offers.size():
		var o: Dictionary = offers[i]
		var b := Button.new()
		b.text = "[%d]  %d %s  for  %d %s" % [i + 1, o["amount"], _nice(o["give"]), o["gain"], _nice(o["get"])]
		_style_button(b)
		b.pressed.connect(func(): trade_requested.emit(i))
		box.add_child(b)
		trade_buttons.append(b)
	trade_panel.visible = true

const ATTITUDE_COLORS = {"hostile": Color("b84a4a"), "neutral": Color("7a5fb0"), "friendly": Color("3f8f5c")}

func show_scout(v: Dictionary) -> void:
	var att: String = v["attitude"]
	scout_header.text = "%s (%s scout) is feeling %s" % [v["name"], "female" if v["gender"] == "f" else "male", att.capitalize()]
	scout_header.add_theme_color_override("font_color", ATTITUDE_COLORS[att])
	scout_stats.text = "Usually %s   |   Mood %+d   |   Relationship %+d" % [v["personality"], v["mood"], v["relationship"]]
	scout_line.text = v["line"]
	for c in scout_options.get_children():
		c.queue_free()
	scout_option_ids.clear()
	var opts: Array = v["options"]
	for i in opts.size():
		var o: Dictionary = opts[i]
		var b := Button.new()
		b.text = "[%d] %s" % [i + 1, o["label"]]
		b.disabled = not o["enabled"]
		_style_button(b)
		var id: String = o["id"]
		b.pressed.connect(func(): scout_choice.emit(id))
		scout_options.add_child(b)
	# keep the panel off the player: bottom of the field unless Ronin is down there
	scout_panel.position = Vector2(24, 130 if float(v.get("player_y", 0.0)) > 380.0 else 452)
	scout_panel.visible = true

func hide_scout() -> void:
	scout_panel.visible = false

func hide_trade() -> void:
	trade_panel.visible = false

func _style_button(b: Button) -> void:
	for state in ["normal", "hover", "pressed", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = {"normal": Color("e9ddf7"), "hover": Color("d8c6f0"), "pressed": Color("c4aee6"), "focus": Color("e9ddf7")}[state]
		sb.set_corner_radius_all(10)
		sb.set_content_margin_all(8)
		sb.set_border_width_all(2)
		sb.border_color = Color("a18aca")
		b.add_theme_stylebox_override(state, sb)
	b.add_theme_color_override("font_color", Config.COL_TEXT)
	b.add_theme_color_override("font_hover_color", Config.COL_TEXT)
	b.add_theme_color_override("font_pressed_color", Config.COL_TEXT)
	b.add_theme_color_override("font_focus_color", Config.COL_TEXT)
	b.focus_mode = Control.FOCUS_NONE

func _nice(k: String) -> String:
	return {"wood": "wood", "grass": "grass", "leaves": "leaf" }.get(k, k)

func toast(text: String) -> void:
	toast_label.text = text
	toast_panel.visible = true
	toast_time = 4.0

func _process(delta: float) -> void:
	if toast_time > 0.0:
		toast_time -= delta
		if toast_time <= 0.0:
			toast_panel.visible = false

func update_view(s: Dictionary) -> void:
	var inv: Dictionary = s["inventory"]
	for k in inv_labels:
		inv_labels[k].text = str(inv[k])
	for i in trade_buttons.size():
		var o: Dictionary = trade_offers[i]
		(trade_buttons[i] as Button).modulate = Color.WHITE if inv[o["give"]] >= o["amount"] else Color(1, 1, 1, 0.5)
	nest_bar.value = s["nest_pct"]
	nest_value.text = "%d%%" % int(s["nest_pct"])
	happy_bar.value = s["happiness"]
	happy_value.text = "%d%%" % int(s["happiness"])
	influence_label.text = "Influence %d (provisional)" % int(s["influence"])
	if s["scent_unlocked"]:
		status_label.text = "Scent: %s (Q)    Posts marked: %d/%d" % ["ON" if s["scent_on"] else "off", s["posts_marked"], Config.POSTS_TO_MARK]
	else:
		status_label.text = "Scent locked until nest reaches %d%% (provisional)    Posts marked: %d/%d" % [int(Config.SCENT_UNLOCK_NEST_PERCENT), s["posts_marked"], Config.POSTS_TO_MARK]
	var lines := PackedStringArray()
	for o in s["objectives"]:
		lines.append(("[x] " if o[1] else "[ ] ") + o[0])
	obj_label.text = "\n".join(lines)
	var mlines := PackedStringArray()
	var dep: Dictionary = s["nest_deposited"]
	var names := {"wood": "Wood", "grass": "Grass", "leaves": "Leaves"}
	for k in Config.NEST_COST:
		var need: int = Config.NEST_COST[k]
		var have: int = mini(dep[k], need)
		mlines.append("%s %d/%d%s" % [names[k], have, need, "  (done)" if have >= need else "  (carrying %d)" % inv[k]])
	mat_label.text = "\n".join(mlines)
	var pr: String = s["prompt"]
	prompt_label.text = pr
	prompt_label.visible = pr != "" and not s.get("shop_open", false)
	var pp: Vector2 = s["player_pos"]
	prompt_label.position = Vector2(maxf(pp.x - 70.0, 4.0), pp.y - 104.0)
	banner.visible = s["won"]
