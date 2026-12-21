extends Node2D
## Runs one scout visit at a time: arrive -> approach Ronin -> talk -> leave.
## Stepped by main.gd (step(delta)); the dialogue panel lives in hud.gd.

const Config = preload("res://scripts/config.gd")
const ScoutScript = preload("res://scripts/scout.gd")
const Dialogue = preload("res://scripts/scout_dialogue.gd")

const TEX = {
	"f_hostile": preload("res://assets/scouts/f_hostile.png"),
	"f_friendly": preload("res://assets/scouts/f_friendly.png"),
	"f_neutral": preload("res://assets/scouts/f_neutral.png"),
	"m_hostile": preload("res://assets/scouts/m_hostile.png"),
	"m_friendly": preload("res://assets/scouts/m_friendly.png"),
	"m_neutral": preload("res://assets/scouts/m_neutral.png"),
}
const COL_BUBBLE = {"hostile": Color("f2a0a0"), "neutral": Color("cdb8f0"), "friendly": Color("a9dfb8")}
const COL_BUBBLE_EDGE = {"hostile": Color("c26a6a"), "neutral": Color("8d74b8"), "friendly": Color("5fae7a")}
const ITEM_NAMES = {"wood": "wood", "grass": "grass", "leaves": "leaves", "crops": "crops"}

enum { IDLE, APPROACH, TALK, LEAVE }

var main: Node2D
var rng: RandomNumberGenerator
var state := IDLE
var timer := Config.SCOUT_FIRST_VISIT_SECONDS
var scout: RefCounted = null
var roster: Array = []            # scouts met this session (in-session memory)
var exit_point := Vector2.ZERO
var approach_time := 0.0
var talk_time := 0.0
var exchanges := 0
var swung_last := false
var offer := {}
var stage := "main"               # "main" choices or "offer" choices
var negotiated := false
var line := ""
var outcome := ""
var walk_time := 0.0
var visits_total := 0

func setup(m: Node2D) -> void:
	main = m
	rng = m.rng
	m.hud.scout_choice.connect(choose)

func is_talking() -> bool:
	return state == TALK

func is_active() -> bool:
	return state != IDLE

# ---------- flow ----------

func can_start() -> bool:
	return main.player != null and not main.won and not main.shop_open and not main.player.is_acting()

func step(delta: float) -> void:
	match state:
		IDLE:
			timer -= delta
			if timer <= 0.0 and can_start():
				spawn()
		APPROACH:
			approach_time += delta
			var target: Vector2 = main.player.position
			if position.distance_to(target) <= Config.SCOUT_TALK_RANGE:
				if can_start():
					begin_talk()
			else:
				_walk_toward(target, delta)
			if state == APPROACH and approach_time >= Config.SCOUT_APPROACH_GIVE_UP:
				_start_leaving()
		TALK:
			talk_time += delta
			if talk_time >= Config.SCOUT_TALK_TIMEOUT:
				outcome = "wandered off"
				scout.apply_event("timeout")
				_end("Hm. Never mind then.")
		LEAVE:
			if _walk_toward(exit_point, delta):
				state = IDLE
				timer = rng.randf_range(Config.SCOUT_VISIT_GAP_MIN, Config.SCOUT_VISIT_GAP_MAX)
				scout = null
	queue_redraw()

func _walk_toward(target: Vector2, delta: float) -> bool:
	var d: Vector2 = target - position
	var step_len: float = Config.SCOUT_WALK_SPEED * delta
	walk_time += delta
	if d.length() <= step_len:
		position = target
		return true
	position += d.normalized() * step_len
	return false

func spawn(forced_personality: String = "") -> void:
	if forced_personality == "" and not roster.is_empty() and rng.randf() < Config.SCOUT_RETURN_CHANCE:
		scout = roster[rng.randi() % roster.size()]
	else:
		scout = ScoutScript.new()
		scout.setup(rng, forced_personality)
	scout.new_visit()
	visits_total += 1
	position = _spawn_point()
	state = APPROACH
	approach_time = 0.0
	main.hud.toast("A scout wanders into your territory.")

func _spawn_point() -> Vector2:
	var t: Rect2 = Config.TERRITORY.grow(-8.0)
	var p := t.position
	for i in 12:
		match rng.randi() % 4:
			0: p = Vector2(t.position.x, rng.randf_range(t.position.y + 60.0, t.end.y))
			1: p = Vector2(t.end.x, rng.randf_range(t.position.y + 150.0, t.end.y))
			2: p = Vector2(rng.randf_range(t.position.x, t.end.x), t.end.y)
			3: p = Vector2(rng.randf_range(t.position.x, t.end.x - 200.0), t.position.y + 130.0)
		if not main.shop_rect.grow(40.0).has_point(p) and p.distance_to(main.player.position) > 200.0:
			return p
	return p

func _exit_point_from(p: Vector2) -> Vector2:
	var t: Rect2 = Config.TERRITORY.grow(-8.0)
	var best := Vector2(t.position.x, p.y)
	var best_d := absf(p.x - t.position.x)
	for c in [Vector2(t.end.x, p.y), Vector2(p.x, t.end.y)]:
		var d: float = p.distance_to(c)
		if d < best_d:
			best_d = d
			best = c
	return Vector2(clampf(best.x, t.position.x, t.end.x), clampf(best.y, t.position.y + 130.0, t.end.y))

func begin_talk() -> void:
	state = TALK
	exchanges = 0
	swung_last = false
	offer = {}
	stage = "main"
	negotiated = false
	outcome = ""
	talk_time = 0.0
	main.player.frozen = true
	var att: String = scout.attitude()
	line = Dialogue.pick(rng, att, "open", _ctx())
	if scout.memory["visits"] > 1:
		line = Dialogue.return_line(att, scout.memory["last_outcome"]) + " " + line
	_render()

func _start_leaving() -> void:
	exit_point = _exit_point_from(position)
	state = LEAVE

func _end(final_line: String) -> void:
	main.hud.hide_scout()
	main.hud.toast("%s: %s" % [scout.scout_name, final_line])
	if main.player != null:
		main.player.frozen = false
	if outcome == "":
		outcome = "chatted"
	scout.memory["last_outcome"] = outcome
	if not roster.has(scout):
		roster.append(scout)
	offer = {}
	_start_leaving()

# ---------- choices ----------

func choose(id: String) -> void:
	if state != TALK:
		return
	talk_time = 0.0
	if id == "ignore":
		var before: String = scout.attitude()
		scout.apply_event("ignore")
		outcome = "ignored"
		_end(Dialogue.pick(rng, before, "ignored", _ctx()))
		return
	if stage == "main":
		match id:
			"engage": _do_engage()
			"trade": _do_trade_request()
			"dismiss": _do_dismiss()
	elif stage == "offer":
		match id:
			"accept": _do_accept()
			"negotiate": _do_negotiate()
			"decline": _do_decline()

func _do_engage() -> void:
	var before: String = scout.attitude()
	scout.apply_event("engage")
	exchanges += 1
	line = Dialogue.pick(rng, before, "engage", _ctx())
	if offer.is_empty() and rng.randf() < Config.SCOUT_OFFER_CHANCE[scout.attitude()]:
		offer = make_offer()
		if not offer.is_empty():
			line += "\n" + Dialogue.pick(rng, scout.attitude(), "offer", _ctx())
	_after_exchange(before)

func _do_trade_request() -> void:
	var before: String = scout.attitude()
	if offer.is_empty():
		offer = make_offer()
	if offer.is_empty():
		exchanges += 1
		line = Dialogue.pick(rng, before, "no_trade", _ctx())
		_after_exchange(before)
		return
	stage = "offer"
	line = Dialogue.pick(rng, before, "offer", _ctx())
	_render()

func _do_dismiss() -> void:
	var before: String = scout.attitude()
	scout.apply_event("dismiss")        # polite: only a small mood dip, never an automatic fight
	outcome = "parted politely"
	_end(Dialogue.pick(rng, before, "dismissed", _ctx()))

func _do_accept() -> void:
	if offer.is_empty() or offer.get("done", false):
		return        # a trade can only ever run once
	var before: String = scout.attitude()
	var err: String = main.try_swap(offer["give"], offer["amount"], offer["get"], offer["gain"])
	if err != "":
		offer = {}
		stage = "main"
		line = "Hm, you can't manage that swap right now (%s)." % err
		_render()
		return
	offer["done"] = true
	main.hud.toast("Traded %d %s for %d %s." % [offer["amount"], offer["give"], offer["gain"], offer["get"]])
	scout.apply_event("trade_accept")
	scout.memory["trades_accepted"] += 1
	outcome = "traded"
	exchanges += 1
	offer = {}
	stage = "main"
	negotiated = false
	line = Dialogue.pick(rng, before, "accepted", _ctx())
	_after_exchange(before)

func _do_decline() -> void:
	var before: String = scout.attitude()
	scout.apply_event("trade_decline")
	scout.memory["trades_declined"] += 1
	outcome = "declined"
	exchanges += 1
	offer = {}
	stage = "main"
	negotiated = false
	line = Dialogue.pick(rng, before, "declined", _ctx())
	_after_exchange(before)

func negotiate_chance() -> float:
	return clampf(0.45 + float(scout.relationship) / 200.0 + float(scout.mood) / 400.0, 0.15, 0.85)

func _do_negotiate() -> void:
	if negotiated or offer.is_empty():
		return
	negotiated = true
	var before: String = scout.attitude()
	exchanges += 1
	if rng.randf() < negotiate_chance():
		offer["gain"] += 1
		scout.apply_event("negotiate_ok")
		line = Dialogue.pick(rng, before, "negotiate_ok", _ctx())
	else:
		scout.apply_event("negotiate_fail")
		line = Dialogue.pick(rng, before, "negotiate_fail", _ctx())
	_after_exchange(before)

## Possible random mood swing, attitude-change line, wrap-up, then redraw the panel.
func _after_exchange(before: String) -> void:
	if not swung_last and rng.randf() < Config.SCOUT_SWING_CHANCE:
		var mag: int = rng.randi_range(Config.SCOUT_SWING_MIN, Config.SCOUT_SWING_MAX)
		swing(mag if rng.randf() < 0.5 else -mag)
		swung_last = true
	else:
		swung_last = false
	_announce_shift(before)
	if exchanges >= Config.SCOUT_MAX_EXCHANGES:
		_end(Dialogue.pick(rng, scout.attitude(), "wrap", _ctx()))
		return
	_render()

## A trivial-reason mood swing (also used directly by tests).
func swing(d_mood: int) -> void:
	scout.adjust(d_mood, 0)
	line += "\n" + Dialogue.swing_line(rng, d_mood > 0)

func _announce_shift(before: String) -> void:
	var after: String = scout.attitude()
	if after != before:
		line += "\n" + Dialogue.shift_line(before, after)

# ---------- trading ----------

## Builds one fair-ish offer from what Ronin actually has; the rate depends on the scout's attitude.
func make_offer() -> Dictionary:
	var att: String = scout.attitude()
	var rate := 1.0
	if att == "friendly":
		rate = Config.SCOUT_FRIENDLY_RATE
	elif att == "hostile":
		rate = Config.SCOUT_HOSTILE_RATE
	var options: Array = []
	for t in Config.SCOUT_TRADES:
		var gain: int = maxi(1, int(round(float(t["gain"]) * rate)))
		if main.inventory[t["give"]] >= t["amount"] and main.inventory[t["get"]] + gain <= Config.INVENTORY_CAP_PER_TYPE:
			options.append({"give": t["give"], "amount": t["amount"], "get": t["get"], "gain": gain, "done": false})
	if options.is_empty():
		return {}
	return options[rng.randi() % options.size()]

func offer_text() -> String:
	if offer.is_empty():
		return ""
	return "Offer: you give %d %s, you get %d %s." % [offer["amount"], ITEM_NAMES[offer["give"]], offer["gain"], ITEM_NAMES[offer["get"]]]

func _ctx() -> Dictionary:
	return {
		"wood": main.inventory["wood"], "leaves": main.inventory["leaves"],
		"grass": main.inventory["grass"], "crops": main.inventory["crops"],
		"nest": int(main.nest_completion()),
	}

# ---------- panel + input ----------

func current_options() -> Array:
	if stage == "offer":
		return [
			{"id": "accept", "label": "Accept", "enabled": true},
			{"id": "negotiate", "label": "Negotiate", "enabled": not negotiated},
			{"id": "decline", "label": "Decline", "enabled": true},
			{"id": "ignore", "label": "Ignore", "enabled": true},
		]
	return [
		{"id": "engage", "label": "Engage", "enabled": true},
		{"id": "trade", "label": "Trade (offer waiting)" if not offer.is_empty() else "Trade", "enabled": true},
		{"id": "dismiss", "label": "Dismiss politely", "enabled": true},
		{"id": "ignore", "label": "Ignore", "enabled": true},
	]

func _render() -> void:
	var text := line
	if stage == "offer":
		text += "\n" + offer_text()
	main.hud.show_scout({
		"name": scout.scout_name, "gender": scout.gender, "attitude": scout.attitude(),
		"personality": scout.personality, "mood": scout.mood, "relationship": scout.relationship,
		"line": text, "options": current_options(), "player_y": main.player.position.y,
	})

func handle_key(keycode: int) -> void:
	if state != TALK:
		return
	if keycode == KEY_ESCAPE:
		choose("ignore")
		return
	var idx := keycode - KEY_1
	var opts := current_options()
	if idx >= 0 and idx < opts.size() and opts[idx]["enabled"]:
		choose(opts[idx]["id"])

# ---------- drawing ----------

func _draw() -> void:
	if state == IDLE or scout == null:
		return
	var tex: Texture2D = TEX[scout.gender + "_" + scout.personality]   # outfit = identity; it never changes
	var moving: bool = state == APPROACH or state == LEAVE
	var bob: float = absf(sin(walk_time * 9.0)) * 3.0 if moving else 0.0
	draw_set_transform(Vector2(0, 2), 0.0, Vector2(1.0, 0.25))
	draw_circle(Vector2.ZERO, 24.0, Color(0, 0, 0, 0.12))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_texture(tex, Vector2(-tex.get_width() / 2.0, -tex.get_height() - bob))
	_draw_attitude_bubble(Vector2(0, -tex.get_height() - 20.0 - bob), scout.attitude())

func _draw_attitude_bubble(c: Vector2, att: String) -> void:
	var r := 13.0 + (2.0 * sin(walk_time * 6.0 + 1.0) if state == TALK else 0.0)
	draw_circle(c, r + 2.0, COL_BUBBLE_EDGE[att])
	draw_circle(c, r, COL_BUBBLE[att])
	var font := ThemeDB.fallback_font
	match att:
		"hostile":
			draw_string(font, c + Vector2(-12, 7), "!", HORIZONTAL_ALIGNMENT_CENTER, 24, 20, Color.WHITE)
		"neutral":
			draw_string(font, c + Vector2(-12, 7), "?", HORIZONTAL_ALIGNMENT_CENTER, 24, 20, Color.WHITE)
		"friendly":
			draw_circle(c + Vector2(-4, -2), 4.5, Color.WHITE)
			draw_circle(c + Vector2(4, -2), 4.5, Color.WHITE)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-8.5, 0), c + Vector2(8.5, 0), c + Vector2(0, 9)]), Color.WHITE)
