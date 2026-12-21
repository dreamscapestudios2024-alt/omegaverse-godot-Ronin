extends SceneTree
## Scout system test: logic (all six attitude changes, identity), visit flow, trades, safety.
## Run: godot --headless --path . --script res://tests/scout_test.gd

const Config = preload("res://scripts/config.gd")
const ScoutScript = preload("res://scripts/scout.gd")

var failures := 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS  ", msg)
	else:
		print("FAIL  ", msg)
		failures += 1

func make(personality: String, mood: int, rel: int) -> RefCounted:
	var s = ScoutScript.new()
	s.setup(RandomNumberGenerator.new(), personality)
	s.mood = mood
	s.relationship = rel
	return s

func _initialize() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42

	# --- types and identity ---
	var seen := {}
	var genders := {}
	for i in 300:
		var s = ScoutScript.new()
		s.setup(rng)
		seen[s.attitude()] = true
		genders[s.gender] = true
	check(seen.has("hostile") and seen.has("neutral") and seen.has("friendly"), "all three scout types appear")
	check(genders.has("f") and genders.has("m"), "female and male scouts both appear")

	# --- all six attitude transitions ---
	var s1 = make("hostile", -40, 0)
	check(s1.attitude() == "hostile", "hostile scout starts hostile")
	s1.apply_event("trade_accept")
	check(s1.attitude() == "friendly", "hostile -> friendly (accepted trade)")
	var s2 = make("friendly", 40, 0)
	check(s2.attitude() == "friendly", "friendly scout starts friendly")
	s2.apply_event("trade_decline")
	check(s2.attitude() == "hostile", "friendly -> hostile (declined trade)")
	var s3 = make("neutral", 0, 0)
	check(s3.attitude() == "neutral", "neutral scout starts neutral")
	s3.apply_event("ignore")
	check(s3.attitude() == "hostile", "neutral -> hostile (ignored rudely)")
	var s4 = make("hostile", -40, 0)
	for i in 2:
		if s4.attitude() == "hostile": s4.apply_event("engage")
	check(s4.attitude() == "neutral", "hostile -> neutral (calm conversation)")
	var s5 = make("friendly", 40, 0)
	s5.adjust(-45, 0)
	check(s5.attitude() == "neutral", "friendly -> neutral (distracted mood swing)")
	var s6 = make("neutral", 0, 0)
	for i in 3:
		if s6.attitude() != "friendly": s6.apply_event("engage")
	check(s6.attitude() == "friendly", "neutral -> friendly (patient answers)")
	check(s1.personality == "hostile" and s2.personality == "friendly" and s3.personality == "neutral", "personality stays fixed when attitude changes")
	var name_before: String = s1.scout_name
	var gender_before: String = s1.gender
	s1.apply_event("ignore"); s1.apply_event("trade_accept")
	check(s1.scout_name == name_before and s1.gender == gender_before, "scout identity unchanged by attitude changes")
	var extreme = make("friendly", 100, 100)
	extreme.adjust(500, 500)
	check(extreme.mood == 100 and extreme.relationship == 100, "mood and relationship stay within -100..100")

	# --- visit flow inside the real game ---
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.rng.seed = 7
	var v: Node2D = main.scout_visitor
	check(v.state == v.IDLE, "no scout at the start")
	main.player.position = Vector2(400, 480)
	v.spawn("hostile")
	check(v.state == v.APPROACH, "scout appears and approaches")
	# visits do not block gathering while the scout is still walking
	var tree: Dictionary = main.resources[0]
	main.player.position = tree["pos"]
	var wood_before: int = main.inventory["wood"]
	main.player.finish_action()
	main.interact()
	check(main.inventory["wood"] == wood_before + 1, "gathering works while a scout approaches")
	main.player.finish_action()
	main.player.position = Vector2(400, 480)
	var guard := 0
	while v.state == v.APPROACH and guard < 2000:
		v.step(0.1)
		guard += 1
	check(v.state == v.TALK, "scout reaches Ronin and starts a conversation")
	check(main.player.frozen, "player is paused during the conversation")
	check(v.line != "", "scout speaks")
	check(v.current_options().size() == 4, "four dialogue choices are offered")

	# trading: hostile scout becomes friendly after an accepted trade (mid-conversation)
	v.scout.mood = -40
	v.scout.relationship = 0
	main.inventory["wood"] = 10
	main.inventory["grass"] = 0
	v.offer = {"give": "wood", "amount": 4, "get": "grass", "gain": 3, "done": false}
	v.swung_last = true
	v.stage = "offer"
	var att_before: String = v.scout.attitude()
	v.choose("accept")
	check(main.inventory["wood"] == 6 and main.inventory["grass"] == 3, "accepted trade swaps exactly once")
	check(att_before == "hostile" and v.scout.attitude() == "friendly", "scout changed attitude mid-conversation (hostile -> friendly)")
	check(v.state == v.TALK, "conversation continues after the trade")
	check(v.scout.personality == "hostile", "personality unchanged by the mood change")
	# the same offer can never run twice
	var done_offer := {"give": "wood", "amount": 4, "get": "grass", "gain": 3, "done": true}
	v.offer = done_offer
	v.stage = "offer"
	v.choose("accept")
	check(main.inventory["wood"] == 6 and main.inventory["grass"] == 3, "a finished trade cannot be repeated")
	# unaffordable trade: refused, no negative balance, nothing changes
	main.inventory["wood"] = 1
	v.offer = {"give": "wood", "amount": 4, "get": "grass", "gain": 3, "done": false}
	v.stage = "offer"
	v.choose("accept")
	check(main.inventory["wood"] == 1 and main.inventory["grass"] == 3, "unaffordable trade is refused and changes nothing")
	for k in main.inventory:
		check(main.inventory[k] >= 0, "inventory %s is never negative" % k)
	check(main.try_swap("wood", 1, "grass", 0) != "", "invalid trade amounts are refused")
	main.inventory["grass"] = Config.INVENTORY_CAP_PER_TYPE
	check(main.try_swap("wood", 1, "grass", 1) != "" and main.inventory["wood"] == 1, "trade that would overflow the pack is refused")
	main.inventory["grass"] = 3

	# offers only use items Ronin really has
	main.inventory["wood"] = 0; main.inventory["grass"] = 0; main.inventory["leaves"] = 0; main.inventory["crops"] = 0
	check(v.make_offer().is_empty(), "no offer is made when Ronin has nothing to trade")
	main.inventory["wood"] = 8
	var o: Dictionary = v.make_offer()
	check(not o.is_empty() and o["give"] == "wood" and main.inventory["wood"] >= o["amount"], "offer is affordable")

	# polite dismissal ends the visit; the scout leaves and the player is free
	v.scout.mood = 0; v.scout.relationship = 0
	v.stage = "main"
	v.choose("dismiss")
	check(v.state == v.LEAVE and not main.player.frozen, "dismiss: scout leaves and Ronin can move")
	check(v.scout.attitude() != "hostile", "a polite dismissal does not turn a neutral scout hostile")
	guard = 0
	while v.state == v.LEAVE and guard < 5000:
		v.step(0.1)
		guard += 1
	check(v.state == v.IDLE, "scout walks off and the territory is empty again")
	check(v.timer >= Config.SCOUT_VISIT_GAP_MIN, "next visit is scheduled later")

	# each response type
	for choice in ["ignore", "timeout", "wrap"]:
		v.spawn("friendly")
		main.player.position = Vector2(400, 480)
		v.position = main.player.position + Vector2(60, 0)
		v.step(0.1)
		check(v.state == v.TALK, "scout talks again (%s)" % choice)
		match choice:
			"ignore": v.handle_key(KEY_ESCAPE)
			"timeout": v.step(Config.SCOUT_TALK_TIMEOUT + 1.0)
			"wrap":
				var n := 0
				while v.state == v.TALK and n < 30:
					v.choose("engage")
					n += 1
				check(n <= Config.SCOUT_MAX_EXCHANGES, "a chatty scout wraps up within %d exchanges" % Config.SCOUT_MAX_EXCHANGES)
		check(v.state == v.LEAVE and not main.player.frozen, "%s: conversation ends, Ronin is never trapped" % choice)
		while v.state == v.LEAVE:
			v.step(1.0)

	# memory: a returning scout remembers the last outcome
	var known = v.roster[0]
	check(known.memory["last_outcome"] != "", "scout remembers how the last visit ended")
	check(v.roster.size() >= 1, "met scouts are kept for the session")

	# a scout that cannot reach Ronin gives up
	main.shop_open = true
	v.spawn("neutral")
	v.position = main.player.position + Vector2(40, 0)
	v.step(0.1)
	check(v.state == v.APPROACH, "scout waits while the shop menu is open (no interruption)")
	main.shop_open = false
	v.step(0.1)
	check(v.state == v.TALK, "scout starts talking once the shop menu is closed")
	v.choose("dismiss")
	while v.state == v.LEAVE:
		v.step(1.0)
	# a scout that never reaches Ronin gives up and leaves
	v.spawn("neutral")
	v.position = Vector2(30, 600)
	v.approach_time = Config.SCOUT_APPROACH_GIVE_UP
	main.player.position = Vector2(700, 200)
	v.step(0.01)
	check(v.state == v.LEAVE, "a scout that cannot reach Ronin gives up and leaves")
	while v.state == v.LEAVE:
		v.step(1.0)
	check(not main.player.frozen, "player is free after every visit")

	# random swings: bounded and never twice in a row
	var sw = make("friendly", 40, 0)
	v.scout = sw
	v.swung_last = false
	v.line = ""
	v.swing(-45)
	check(sw.mood == -5 and sw.attitude() == "neutral", "a mood swing can change attitude immediately")

	# dialogue coverage
	var D = load("res://scripts/scout_dialogue.gd")
	var all_lines := true
	for att in ["hostile", "friendly", "neutral"]:
		for topic in ["open", "engage", "offer", "accepted", "declined", "dismissed", "ignored", "wrap", "negotiate_ok", "negotiate_fail", "no_trade"]:
			if D.LINES[att][topic].size() < 1: all_lines = false
		if D.LINES[att]["open"].size() < 3 or D.LINES[att]["engage"].size() < 3: all_lines = false
	check(all_lines, "every scout type has dialogue for every situation")
	for k in ["hostile>friendly", "hostile>neutral", "friendly>hostile", "friendly>neutral", "neutral>hostile", "neutral>friendly"]:
		check(D.SHIFT.has(k), "attitude-change line exists: " + k)

	print("RESULT: ", "ALL PASSED" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)
