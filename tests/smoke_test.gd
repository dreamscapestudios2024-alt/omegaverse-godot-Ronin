extends SceneTree
## Headless gameplay smoke test: plays the whole Stage 1 loop through the real
## game script and fails (exit 1) if anything is off.
## Run: godot --headless --path . --script res://tests/smoke_test.gd

var failures := 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS  ", msg)
	else:
		print("FAIL  ", msg)
		failures += 1

func act(main: Node) -> void:
	main.player.finish_action()      # animations are visual only; skip waiting for them in tests
	main.interact()

func find_empty_point(main: Node) -> Vector2:
	var t: Rect2 = main.Config.TERRITORY
	var y := t.position.y + 60.0
	while y < t.end.y - 40.0:
		var x := t.position.x + 60.0
		while x < t.end.x - 60.0:
			var p := Vector2(x, y)
			var ok: bool = p.distance_to(main.nest_pos) > 140.0 and not main.plot_rect.grow(110.0).has_point(p)
			for r in main.resources:
				if p.distance_to(r["pos"]) < 140.0: ok = false
			for post in main.posts:
				if p.distance_to(post["pos"]) < 140.0: ok = false
			if ok: return p
			x += 20.0
		y += 20.0
	return Vector2(-999, -999)

func _initialize() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	check(main.music != null and main.music.players["main"].stream.loop and main.music.players["shop"].stream.loop, "both music tracks are set up and loop")
	main.music.set_context("dark")
	check(main.music.context == "dark" and main.music.players["dark"].stream.loop, "dark track is available and loops")
	main.music.set_context("main")
	main.open_shop()
	main._process(0.01)
	check(main.music.context == "shop", "shop track plays while the trader menu is open")
	main.close_shop()
	main._process(0.01)
	check(main.music.context == "main", "main track returns after leaving the shop")
	main.music.toggle_mute()
	check(main.music.muted, "M mutes the music")
	main.music.toggle_mute()
	check(main.nest_completion() == 0.0, "nest starts at 0%")
	check(not main.scent_unlocked, "scent starts locked")

	# gather everything
	for r in main.resources:
		main.player.position = r["pos"]
		for i in 4:
			act(main)
	var leaves_total: int = main.inventory["leaves"] + main.nest_deposited["leaves"]   # a grass node near the nest may auto-deposit
	check(leaves_total == 3, "each felled tree gave 1 leaf (got %d)" % leaves_total)
	check(main.total_gathered == 21, "gathered 18 items from 6 nodes + 3 leaves from felled trees (got %d)" % main.total_gathered)

	# environmental respawn: depleted nodes stay empty ~1 minute, then regrow
	var tree_start: Array = []
	for r in main.resources:
		if r["type"] == "wood": tree_start.append(r["pos"])
	var all_empty := true
	for r in main.resources:
		if r["charges"] != 0: all_empty = false
	check(all_empty, "all gathered nodes are depleted")
	main._process(30.0)
	check(main.resources[0]["charges"] == 0, "trees still regrowing after 30s")
	main._process(31.0)
	var moved := 0
	var in_bounds := true
	var spaced := true
	var trees: Array = []
	for r in main.resources:
		if r["type"] == "wood": trees.append(r)
	for i in trees.size():
		if trees[i]["pos"].distance_to(tree_start[i]) >= main.TREE_MOVE_MIN_DISTANCE: moved += 1
		if not main.Config.TERRITORY.has_point(trees[i]["pos"]): in_bounds = false
		for j in range(i + 1, trees.size()):
			if trees[i]["pos"].distance_to(trees[j]["pos"]) < 100.0: spaced = false
	check(moved >= 1, "trees regrow at a different spot (%d of %d moved)" % [moved, trees.size()])
	check(in_bounds, "regrown trees stay inside the territory")
	check(spaced, "regrown trees do not overlap each other")
	var all_back := true
	for r in main.resources:
		if r["charges"] != 3: all_back = false
	check(all_back, "all nodes respawned after ~1 minute")

	# more harvest rounds (each felled tree = +1 leaf = 10% of the nest's leaf need)
	for round in 4:
		if round > 0: main._process(61.0)
		main.player.position = main.nest_pos   # unload so the pack never fills
		act(main)
		main.inventory["wood"] = 0   # spare wood/grass is not needed; keep the pack from filling
		main.inventory["grass"] = 0
		for r in main.resources:
			main.player.position = r["pos"]
			for i in 4:
				act(main)
	leaves_total = main.inventory["leaves"] + main.nest_deposited["leaves"]
	check(leaves_total >= 10, "leaves come from felling trees (got %d)" % leaves_total)

	# interacting far from anything does nothing
	main.player.position = find_empty_point(main)
	var before: int = main.total_gathered
	act(main)
	check(main.total_gathered == before, "no interaction at unrealistic distance")

	# deposit at nest
	main.player.position = main.nest_pos
	act(main)
	check(main.nest_completion() == 100.0, "nest reaches 100%% (got %f)" % main.nest_completion())
	check(main.inventory["wood"] >= 0 and main.inventory["grass"] >= 0 and main.inventory["leaves"] >= 0, "inventory never negative")
	main._process(0.1)
	check(main.scent_unlocked, "scent unlocked at threshold")
	check(main.happiness() > 85.0, "happiness reflects nest (%f)" % main.happiness())

	# posts: mark each, then confirm duplicates are not double-counted
	for p in main.posts:
		main.player.position = p["pos"]
		act(main)
		act(main)
	check(main.posts_marked() == 4, "4 posts marked exactly once")

	# trader: swap wood/grass for leaves; refuse without enough; full wood pack must not block felling
	main.inventory["wood"] = 5
	main.inventory["leaves"] = 0
	check(main.trade(0), "trade 5 wood for 1 leaf")
	check(main.inventory["wood"] == 0 and main.inventory["leaves"] == 1, "trade deducted wood and gave a leaf")
	check(not main.trade(0), "cannot trade without enough wood")
	main.inventory["grass"] = 4
	check(main.trade(1) and main.inventory["leaves"] == 2, "trade 4 grass for 1 leaf")
	main.inventory["wood"] = 20
	main.inventory["leaves"] = 0
	var tree: Dictionary = trees[0]
	tree["charges"] = 3
	main.player.position = tree["pos"]
	for i in 3: act(main)
	check(tree["charges"] == 0 and main.inventory["leaves"] == 1 and main.inventory["wood"] == 23, "felling a tree gives 3 wood and 1 leaf even with lots of wood carried")
	main.open_shop()
	check(main.player.frozen, "player frozen while the shop menu is open")
	main.close_shop()
	check(not main.player.frozen, "player free after leaving the shop")
	var pb: Vector2 = main.shop_rect.get_center()
	main.player.position = pb + Vector2(-200, 0)
	main.player.blockers = [main.shop_rect]
	check(main.player._blocked(pb), "shop footprint blocks walking")

	# wood has no pack limit
	main.inventory["wood"] = 500
	tree["charges"] = 3
	main.player.position = tree["pos"]
	for i in 3: act(main)
	check(main.inventory["wood"] == 503, "wood can be collected beyond the old limit of 20 (got %d)" % main.inventory["wood"])

	# nothing has a pack limit
	var grass_node: Dictionary = {}
	for r in main.resources:
		if r["type"] == "grass": grass_node = r
	main.inventory["grass"] = 400
	main.inventory["leaves"] = 400
	grass_node["charges"] = 3
	main.player.position = grass_node["pos"]
	for i in 3: act(main)
	check(main.inventory["grass"] == 403, "grass is not capped (got %d)" % main.inventory["grass"])
	main.inventory["wood"] = 10
	check(main.trade(0) and main.inventory["leaves"] == 401, "leaves are not capped either")

	# crop
	main.player.position = main.plot_rect.get_center()
	act(main)
	check(main.crop_state == main.CROP_GROWING, "crop planted")
	act(main)
	check(main.crop_state == main.CROP_GROWING and not main.crop_harvested, "cannot harvest before regrowth")
	main._process(100.0)
	check(main.crop_state == main.CROP_READY, "crop ready after growth time")
	act(main)
	check(main.crop_harvested, "crop harvested")

	main._process(0.1)
	check(main.won, "all objectives complete -> win")

	print("RESULT: ", "ALL PASSED" if failures == 0 else "%d FAILED" % failures)
	quit(0 if failures == 0 else 1)
