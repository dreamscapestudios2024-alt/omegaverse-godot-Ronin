extends Node2D
## Stage 1 world: gather -> farm -> build nest -> unlock scent -> mark posts.
## Tunable numbers live in scripts/config.gd.

const Config = preload("res://scripts/config.gd")
const PlayerScript = preload("res://scripts/player.gd")
const TreeArt = preload("res://scripts/tree_art.gd")
const HudScript = preload("res://scripts/hud.gd")
const ScoutVisitorScript = preload("res://scripts/scout_visitor.gd")
const TEX_SHOP = preload("res://assets/shop/shop.png")
const TRADER_TEX = {
	"idle": preload("res://assets/trader/trader_idle.png"),
	"wave": preload("res://assets/trader/trader_wave.png"),
	"offer": preload("res://assets/trader/trader_offer.png"),
	"happy": preload("res://assets/trader/trader_happy.png"),
	"think": preload("res://assets/trader/trader_think.png"),
}
const TRADER_NOTICE_RANGE = 130.0

# Tree timing (seconds after the final axe blow lands): fall frames, logs, fade, then an empty patch
const TREE_FALL_FRAME_SECONDS = 0.14
const TREE_LOGS_UNTIL = 0.88
const TREE_FADE1_UNTIL = 1.0
const TREE_FADE2_UNTIL = 1.13
const TREE_EMPTY_SECONDS = 4.0       # bare patch before the first seedling appears
const TREE_MOVE_MIN_DISTANCE = 150.0 # a regrown tree appears at least this far from where it fell
const TREE_GROW_SCALE = 0.9          # growth frames are drawn a touch smaller so the last stage matches a full tree
const TREE_GROW_BLEND_FROM = 0.9     # growth progress where the young tree cross-fades into the full tree

const TEX_RESOURCE = {
	"grass": preload("res://assets/items/icon_grass.png"),
	"leaves": preload("res://assets/items/icon_leaf.png"),
}
const TEX_PLOT_EMPTY = preload("res://assets/items/plot_empty.png")
const TEX_PLOT_SEEDED = preload("res://assets/items/plot_seeded.png")
const TEX_PLOT_SPROUT = preload("res://assets/items/plot_sprout.png")
const TEX_PLOT_GROWING = preload("res://assets/items/plot_growing.png")
const TEX_PLOT_RIPE = preload("res://assets/items/plot_ripe.png")
const PLOT_SIZE = Vector2(150, 90)
const PLOT_PAD = Vector2(11, 44)     # transparent margin around the soil in the plot textures

const CROP_EMPTY = 0
const CROP_GROWING = 1
const CROP_READY = 2

var player: Node2D
var hud: CanvasLayer

var inventory := {"wood": 0, "grass": 0, "leaves": 0, "crops": 0}
var nest_deposited := {"wood": 0, "grass": 0, "leaves": 0}
var total_gathered := 0
var crop_state := CROP_EMPTY
var crop_timer := 0.0
var crop_harvested := false
var resources: Array = []
var posts: Array = []
var scent_unlocked := false
var scent_on := false
var won := false
var time := 0.0
var last_tier := 0
var current_prompt := ""
var shop_open := false
var scout_visitor: Node2D
var trader_pose := "idle"
var trader_pose_until := 0.0     # time until a temporary pose (happy/think) ends
var shop_rect := Rect2()

var nest_pos := Vector2(444, 354)
var plot_rect := Rect2()
var scent_trail := PackedVector2Array()
var rng := RandomNumberGenerator.new()
var speckles := PackedVector2Array()

func _ready() -> void:
	rng.randomize()
	var t: Rect2 = Config.TERRITORY
	plot_rect = Rect2(t.position.x + 50, t.end.y - PLOT_SIZE.y - 44.0, PLOT_SIZE.x, PLOT_SIZE.y)
	_add_resources()
	_add_posts(t)
	_add_trail()
	_add_speckles(t)
	hud = HudScript.new()
	add_child(hud)
	scout_visitor = ScoutVisitorScript.new()
	add_child(scout_visitor)
	player = PlayerScript.new()
	player.bounds = t.grow(-Config.PLAYER_RADIUS)
	shop_rect = Rect2(Config.SHOP_POS - Vector2(TEX_SHOP.get_width() / 2.0, TEX_SHOP.get_height()), TEX_SHOP.get_size())
	player.blockers = [shop_rect.grow(2.0)]
	hud.trade_requested.connect(trade)
	hud.trade_closed.connect(close_shop)
	scout_visitor.setup(self)
	player.position = nest_pos + Vector2(0, 90)
	add_child(player)
	hud.toast("Welcome! Chop trees (each felled tree drops 1 leaf), pick grass, and trade spare wood at the shop. Press E.")

func _add_resources() -> void:
	# Leaves are no longer separate nodes: felling a tree drops one leaf. Grass is scattered around the territory.
	var defs := [
		["wood", Vector2(100, 270)],
		["wood", Vector2(270, 270)],
		["wood", Vector2(440, 265)],
		["grass", Vector2(330, 430)], ["grass", Vector2(540, 395)], ["grass", Vector2(650, 450)],
	]
	for d in defs:
		resources.append({"type": d[0], "pos": d[1], "charges": Config.RESOURCE_CHARGES, "regrow": 0.0, "total": Config.RESPAWN_SECONDS[d[0]]})

func _add_posts(t: Rect2) -> void:
	var inset := 32.0
	for p in [
		Vector2(t.position.x + inset, t.position.y + inset),
		Vector2(t.end.x - inset, t.position.y + inset),
		Vector2(t.position.x + inset, t.end.y - inset),
		Vector2(t.end.x - inset, t.end.y - inset),
	]:
		posts.append({"pos": p, "marked": false})

func _add_trail() -> void:
	# Pre-placed sample trail (single character, so no real NPC scents yet).
	for i in 36:
		scent_trail.append(Vector2(100.0 + i * 19.5, 300.0 + sin(i * 0.45) * 60.0))

func _add_speckles(t: Rect2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 140:
		speckles.append(Vector2(rng.randf_range(t.position.x + 8, t.end.x - 8), rng.randf_range(t.position.y + 8, t.end.y - 8)))

# ---------- derived values ----------

func nest_completion() -> float:
	var have := 0
	var need := 0
	for k in Config.NEST_COST:
		need += Config.NEST_COST[k]
		have += mini(nest_deposited[k], Config.NEST_COST[k])
	return float(have) / float(need) * 100.0

func nest_tier() -> int:
	return mini(int(nest_completion() / float(Config.NEST_MILESTONE_STEP)), 100 / Config.NEST_MILESTONE_STEP)

func happiness() -> float:
	var h: float = nest_completion() * Config.HAPPINESS_PER_NEST_PERCENT
	if crop_harvested:
		h += Config.HAPPINESS_CROP_BONUS
	return clampf(h, 0.0, 100.0)

func influence() -> float:
	return happiness() * Config.INFLUENCE_FROM_HAPPINESS   # PROVISIONAL stand-in

func scent_range() -> float:
	return Config.SCENT_BASE_RANGE + influence() * Config.SCENT_RANGE_PER_INFLUENCE

func posts_marked() -> int:
	var n := 0
	for p in posts:
		if p["marked"]:
			n += 1
	return n

func objectives() -> Array:
	return [
		["Gather materials (%d/%d)" % [mini(total_gathered, Config.GATHER_OBJECTIVE_AMOUNT), Config.GATHER_OBJECTIVE_AMOUNT], total_gathered >= Config.GATHER_OBJECTIVE_AMOUNT],
		["Build the nest to 100%", nest_completion() >= 100.0],
		["Unlock scent (nest %d%%)" % int(Config.SCENT_UNLOCK_NEST_PERCENT), scent_unlocked],
		["Mark all %d posts (%d/%d)" % [Config.POSTS_TO_MARK, posts_marked(), Config.POSTS_TO_MARK], posts_marked() >= Config.POSTS_TO_MARK],
		["Harvest the crop", crop_harvested],
	]

# ---------- tree respawn location ----------

func _pick_tree_spot(tree: Dictionary) -> Vector2:
	var t: Rect2 = Config.TERRITORY
	var old: Vector2 = tree["pos"]
	for i in 80:
		var c := Vector2(
			rng.randf_range(t.position.x + 80.0, t.end.x - 80.0),
			rng.randf_range(t.position.y + 135.0, t.end.y - 50.0))
		if _tree_spot_ok(c, tree, old):
			return c
	return old        # nowhere suitable found: regrow in place

func _tree_spot_ok(c: Vector2, tree: Dictionary, old: Vector2) -> bool:
	if c.distance_to(old) < TREE_MOVE_MIN_DISTANCE:
		return false
	for o in resources:
		if o == tree:
			continue
		var min_d := 120.0 if o["type"] == "wood" else 90.0
		if c.distance_to(o["pos"]) < min_d:
			return false
	if c.distance_to(nest_pos) < Config.NEST_RADIUS + 70.0:
		return false
	if plot_rect.grow(70.0).has_point(c):
		return false
	if shop_rect.grow(60.0).has_point(c) or c.distance_to(Config.TRADER_POS) < 100.0:
		return false
	for p in posts:
		if c.distance_to(p["pos"]) < 70.0:
			return false
	if player != null and c.distance_to(player.position) < 90.0:
		return false
	return true

# ---------- interaction ----------

func find_target() -> Dictionary:
	var p: Vector2 = player.position
	var best := {}
	var best_d: float = Config.INTERACT_RANGE
	for r in resources:
		if r["charges"] <= 0:
			continue
		var d: float = p.distance_to(r["pos"]) - 28.0
		if d < best_d:
			best_d = d
			best = {"kind": "resource", "ref": r, "label": "E: chop tree" if r["type"] == "wood" else "E: gather " + r["type"]}
	# farm plot (closest point on rectangle)
	var cp := Vector2(clampf(p.x, plot_rect.position.x, plot_rect.end.x), clampf(p.y, plot_rect.position.y, plot_rect.end.y))
	var dp: float = p.distance_to(cp)
	if dp < best_d and crop_state != CROP_GROWING:
		best_d = dp
		best = {"kind": "plot", "label": "E: plant crop" if crop_state == CROP_EMPTY else "E: harvest crop"}
	# nest
	if nest_completion() < 100.0:
		var dn: float = p.distance_to(nest_pos) - Config.NEST_RADIUS
		if dn < best_d:
			best_d = dn
			best = {"kind": "nest", "label": "E: add materials to nest"}
	# trader
	var dt: float = p.distance_to(Config.TRADER_POS) - 30.0
	if dt < best_d:
		best_d = dt
		best = {"kind": "trader", "label": "E: trade with the trader"}
	# boundary posts
	for post in posts:
		if post["marked"]:
			continue
		var dq: float = p.distance_to(post["pos"]) - 10.0
		if dq < best_d:
			best_d = dq
			best = {"kind": "post", "ref": post, "label": "E: mark post" if scent_unlocked else "Post (scent locked)"}
	return best

func interact() -> void:
	if won or player == null:
		return
	if player.is_acting():
		return        # let the current animation finish (one action at a time)
	var t := find_target()
	if t.is_empty():
		return
	match t["kind"]:
		"resource":
			_gather(t["ref"])
		"plot":
			_use_plot()
		"nest":
			_deposit()
		"trader":
			open_shop()
		"post":
			_mark_post(t["ref"])

func _gather(r: Dictionary) -> void:
	if r["charges"] <= 0:
		return
	var type: String = r["type"]
	# A full pack of wood must never stop you felling a tree (the leaf matters); the spare log is just left behind.
	var pack_full: bool = inventory[type] >= Config.INVENTORY_CAP_PER_TYPE
	if pack_full and type != "wood":
		hud.toast("Your pack is full of %s." % type)
		return
	r["charges"] -= 1
	if r["charges"] <= 0:
		r["regrow"] = r["total"]
	if not pack_full:
		inventory[type] += 1
		total_gathered += 1
	if type == "wood" and r["charges"] <= 0 and inventory["leaves"] < Config.INVENTORY_CAP_PER_TYPE:
		inventory["leaves"] += 1
		total_gathered += 1
		hud.toast("+1 leaf (the tree fell)" if pack_full else "+1 wood, +1 leaf (the tree fell)")
	else:
		hud.toast("+1 %s" % type)
	if player == null:
		return
	if type == "wood":
		# Step in beside the trunk on the side we came from; the axe poses face left, so mirror when we are left of it.
		var tree_pos: Vector2 = r["pos"]
		var side := 1.0 if player.position.x >= tree_pos.x else -1.0
		r["hit_at"] = time + PlayerScript.CHOP_HIT_SECONDS
		r["hit_side"] = side
		player.play_action("chop_last" if r["charges"] <= 0 else "chop", side < 0.0, Vector2(tree_pos.x + side * 44.0, tree_pos.y + 4.0))
	else:
		player.play_action("pick")

func _use_plot() -> void:
	if crop_state == CROP_EMPTY:
		crop_state = CROP_GROWING
		crop_timer = Config.CROP_GROW_SECONDS
		player.play_action("plant")
		hud.toast("Planted a crop. It will be ready in %d seconds." % int(Config.CROP_GROW_SECONDS))
	elif crop_state == CROP_READY:
		crop_state = CROP_EMPTY
		player.play_action("harvest")
		inventory["crops"] += 1
		if not crop_harvested:
			hud.toast("First harvest! Happiness +%d (provisional)." % int(Config.HAPPINESS_CROP_BONUS))
		else:
			hud.toast("Harvested another crop.")
		crop_harvested = true

func _deposit() -> void:
	var moved := 0
	for k in Config.NEST_COST:
		var room: int = Config.NEST_COST[k] - nest_deposited[k]
		var n: int = mini(inventory[k], room)
		if n > 0:
			inventory[k] -= n
			nest_deposited[k] += n
			moved += n
	if moved == 0:
		hud.toast("The nest needs wood, grass and leaves. Gather some first!")
	else:
		hud.toast("Added %d materials. Nest %d%% complete." % [moved, int(nest_completion())])

func open_shop() -> void:
	shop_open = true
	player.frozen = true
	trader_pose = "offer"
	hud.show_trade(Config.TRADE_OFFERS)

func close_shop() -> void:
	shop_open = false
	if player != null:
		player.frozen = false
	trader_pose = "idle"
	hud.hide_trade()

## Atomic swap: returns "" on success, otherwise the reason it was refused (nothing changes on refusal).
func try_swap(give: String, amount: int, get: String, gain: int) -> String:
	if amount <= 0 or gain <= 0 or not inventory.has(give) or not inventory.has(get):
		return "invalid trade"
	if inventory[give] < amount:
		return "not enough %s" % give
	if inventory[get] + gain > Config.INVENTORY_CAP_PER_TYPE:
		return "no room for %s" % get
	inventory[give] -= amount
	inventory[get] += gain
	return ""

func trade(i: int) -> bool:
	if i < 0 or i >= Config.TRADE_OFFERS.size():
		return false
	var o: Dictionary = Config.TRADE_OFFERS[i]
	var err := try_swap(o["give"], o["amount"], o["get"], o["gain"])
	if err != "":
		hud.toast("You need %d %s for that trade." % [o["amount"], o["give"]] if err.begins_with("not enough") else "Your pack has no room for more %s." % o["get"])
		_trader_react("think")
		return false
	hud.toast("Traded %d %s for %d %s." % [o["amount"], o["give"], o["gain"], o["get"]])
	_trader_react("happy")
	return true

func _trader_react(pose: String) -> void:
	trader_pose = pose
	trader_pose_until = time + 1.3

func _mark_post(post: Dictionary) -> void:
	if post["marked"]:
		return
	if not scent_unlocked:
		hud.toast("Scent is locked until the nest reaches %d%% (provisional)." % int(Config.SCENT_UNLOCK_NEST_PERCENT))
		return
	post["marked"] = true
	hud.toast("Post marked (%d/%d)." % [posts_marked(), Config.POSTS_TO_MARK])

func toggle_scent() -> void:
	if not scent_unlocked:
		hud.toast("Scent is locked until the nest reaches %d%% (provisional)." % int(Config.SCENT_UNLOCK_NEST_PERCENT))
		return
	scent_on = not scent_on

func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_R:
		get_tree().reload_current_scene()
		return
	if scout_visitor.is_talking():
		scout_visitor.handle_key(key.keycode)
		return
	if shop_open:
		match key.keycode:
			KEY_1:
				trade(0)
			KEY_2:
				trade(1)
			KEY_E, KEY_ESCAPE:
				close_shop()
		return
	match key.keycode:
		KEY_E:
			interact()
		KEY_Q:
			toggle_scent()
		KEY_R:
			get_tree().reload_current_scene()

# ---------- per-frame ----------

func _process(delta: float) -> void:
	time += delta
	scout_visitor.step(delta)
	if crop_state == CROP_GROWING:
		crop_timer -= delta
		if crop_timer <= 0.0:
			crop_timer = 0.0
			crop_state = CROP_READY
			hud.toast("Your crop is ready to harvest!")
	for r in resources:
		if r["charges"] <= 0:
			r["regrow"] -= delta
			if r["regrow"] > 0.0 and r["type"] == "wood" and not r.get("moved", false) \
					and time >= float(r.get("hit_at", 0.0)) + TREE_FADE2_UNTIL:
				# the felled tree is gone: the next one grows at a different spot
				r["pos"] = _pick_tree_spot(r)
				r["moved"] = true
			if r["regrow"] <= 0.0:
				r["moved"] = false
				r["charges"] = Config.RESOURCE_CHARGES
	if not scent_unlocked and nest_completion() >= Config.SCENT_UNLOCK_NEST_PERCENT:
		scent_unlocked = true
		scent_on = true
		hud.toast("Scent unlocked! Press Q to toggle the glowing trail.")
	var tier := nest_tier()
	if tier > last_tier:
		hud.toast("Nest milestone: %d%%! It looks cosier." % (tier * Config.NEST_MILESTONE_STEP))
	last_tier = tier
	if not won and objectives().all(func(o): return o[1]):
		won = true
	if trader_pose in ["happy", "think"] and time >= trader_pose_until:
		trader_pose = "offer" if shop_open else "idle"
	elif not shop_open and trader_pose in ["idle", "wave"]:
		trader_pose = "wave" if player.position.distance_to(Config.TRADER_POS) < TRADER_NOTICE_RANGE else "idle"
	var target := find_target()
	current_prompt = "" if (won or target.is_empty() or player.is_acting() or scout_visitor.is_talking()) else str(target["label"])
	hud.update_view({
		"inventory": inventory,
		"nest_pct": nest_completion(),
		"nest_deposited": nest_deposited,
		"happiness": happiness(),
		"influence": influence(),
		"scent_unlocked": scent_unlocked,
		"scent_on": scent_on,
		"posts_marked": posts_marked(),
		"objectives": objectives(),
		"prompt": current_prompt,
		"player_pos": player.position,
		"won": won,
		"shop_open": shop_open,
		"inventory_for_trade": inventory,
	})
	queue_redraw()

# ---------- drawing (primitive placeholder art) ----------

func _draw() -> void:
	var t: Rect2 = Config.TERRITORY
	draw_rect(Rect2(Vector2.ZERO, get_viewport_rect().size), Config.COL_BG)
	draw_rect(t, Config.COL_GRASS)
	for s in speckles:
		draw_line(s, s + Vector2(3, -6), Config.COL_SPECKLE, 2.0)
	draw_rect(t, Config.COL_BORDER, false, 4.0)
	_draw_plot()
	draw_texture(TEX_SHOP, shop_rect.position)
	_draw_trader()
	for r in resources:
		_draw_resource(r)
	_draw_nest()
	for p in posts:
		_draw_post(p)
	if scent_unlocked and scent_on and player != null:
		_draw_scent()

func _draw_trader() -> void:
	var tex: Texture2D = TRADER_TEX[trader_pose]
	var bob := 0.0 if shop_open else sin(time * 2.2) * 1.2
	draw_set_transform(Config.TRADER_POS + Vector2(0, 2), 0.0, Vector2(1, 0.25))
	draw_circle(Vector2.ZERO, 26.0, Color(0, 0, 0, 0.12))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_texture(tex, Config.TRADER_POS - Vector2(tex.get_width() / 2.0, tex.get_height() + bob))

func _draw_plot() -> void:
	var tex: Texture2D = TEX_PLOT_EMPTY
	if crop_state == CROP_GROWING:
		var prog := 1.0 - crop_timer / Config.CROP_GROW_SECONDS
		if prog < 0.34:
			tex = TEX_PLOT_SEEDED
		elif prog < 0.67:
			tex = TEX_PLOT_SPROUT
		else:
			tex = TEX_PLOT_GROWING
	elif crop_state == CROP_READY:
		tex = TEX_PLOT_RIPE
	draw_texture(tex, plot_rect.position - PLOT_PAD)
	if crop_state == CROP_READY:
		_draw_star(Vector2(plot_rect.end.x - 6.0, plot_rect.position.y - 34.0), 9.0 + 2.0 * sin(time * 4.0))
		_draw_star(Vector2(plot_rect.position.x + 8.0, plot_rect.position.y - 12.0), 6.0 + 1.5 * sin(time * 5.0 + 1.0))

func _draw_star(c: Vector2, r: float) -> void:
	var pts := PackedVector2Array()
	for i in 8:
		var a := TAU * i / 8.0 - PI / 2.0
		var rad := r if i % 2 == 0 else r * 0.3
		pts.append(c + Vector2(cos(a), sin(a)) * rad)
	draw_colored_polygon(pts, Color("ffe38a"))

func _tree_frame(r: Dictionary, hit_age: float) -> Texture2D:
	# Chop damage shows after each blow lands; the last blow topples the tree.
	var shown: int = r["charges"] + (1 if hit_age < 0.0 else 0)      # blow not landed yet -> previous look
	if shown >= 1:
		return TreeArt.CUT[Config.RESOURCE_CHARGES - shown] if shown <= Config.RESOURCE_CHARGES else TreeArt.CUT[0]
	if hit_age < 0.7:
		return TreeArt.CUT[3 + mini(int(hit_age / TREE_FALL_FRAME_SECONDS), 4)]     # falling (frames 4-8)
	if hit_age < TREE_LOGS_UNTIL:
		return TreeArt.CUT[8]
	if hit_age < TREE_FADE1_UNTIL:
		return TreeArt.CUT[9]
	if hit_age < TREE_FADE2_UNTIL:
		return TreeArt.CUT[10]
	var elapsed: float = r["total"] - r["regrow"]
	if elapsed < TREE_EMPTY_SECONDS:
		return TreeArt.CUT[11]
	var g: float = (elapsed - TREE_EMPTY_SECONDS) / maxf(r["total"] - TREE_EMPTY_SECONDS, 1.0)
	return TreeArt.GROW[clampi(int(g * TreeArt.GROW.size()), 0, TreeArt.GROW.size() - 1)]

func _draw_resource(r: Dictionary) -> void:
	var pos: Vector2 = r["pos"]
	var type: String = r["type"]
	var base := pos + Vector2(0, 20)       # ground point under the node
	var hit_age: float = time - float(r.get("hit_at", -10.0))
	if type == "wood":
		var tex := _tree_frame(r, hit_age)
		var shake := 0.0
		if r["charges"] > 0 and hit_age >= 0.0 and hit_age < 0.35:
			shake = sin(hit_age * 70.0) * 3.0 * (1.0 - hit_age / 0.35)
		var sz := tex.get_size()
		if TreeArt.GROW.has(tex):
			var blend := 0.0
			var elapsed: float = r["total"] - r["regrow"]
			var g: float = (elapsed - TREE_EMPTY_SECONDS) / maxf(r["total"] - TREE_EMPTY_SECONDS, 1.0)
			blend = clampf((g - TREE_GROW_BLEND_FROM) / (1.0 - TREE_GROW_BLEND_FROM), 0.0, 1.0)
			var gs := sz * TREE_GROW_SCALE
			draw_texture_rect(tex, Rect2(base + Vector2(-gs.x / 2.0, 3.0 - gs.y), gs), false, Color(1, 1, 1, 1.0 - blend))
			if blend > 0.0:
				var full: Texture2D = TreeArt.CUT[0]
				draw_texture(full, base + Vector2(-full.get_size().x / 2.0, 3.0 - full.get_size().y), Color(1, 1, 1, blend))
		else:
			draw_texture(tex, base + Vector2(shake - sz.x / 2.0, 3.0 - sz.y))
		_draw_chips(r, hit_age)
		return
	var tex2: Texture2D = TEX_RESOURCE[type]
	var grown: bool = r["charges"] > 0
	var p := 1.0 if grown else clampf(1.0 - r["regrow"] / r["total"], 0.0, 1.0)   # regrowth progress 0..1
	var sc2 := 1.0 if grown else 0.3 + 0.7 * p                                    # regrows from a tiny shoot
	var size2 := tex2.get_size() * sc2
	draw_texture_rect(tex2, Rect2(pos + Vector2(-size2.x / 2.0, 12.0 - size2.y), size2), false, Color(1, 1, 1, 1.0 if grown else 0.75))

func _draw_chips(r: Dictionary, hit_age: float) -> void:
	# little wood chips flying away from the axe blow
	if hit_age < 0.0 or hit_age > 0.5:
		return
	var pos: Vector2 = r["pos"]
	var side: float = r.get("hit_side", 1.0)
	var origin := Vector2(pos.x + side * 12.0, pos.y + 4.0)
	var fade := 1.0 - hit_age / 0.5
	for i in 7:
		var v := Vector2(side * (30.0 + 14.0 * i), -110.0 + 12.0 * i)
		var cp := origin + v * hit_age + Vector2(0.0, 300.0 * hit_age * hit_age)
		draw_rect(Rect2(cp, Vector2(5, 3)), Color(0.89, 0.76, 0.6, fade))

func _draw_nest() -> void:
	var tier := nest_tier()
	var c := nest_pos
	var rad: float = Config.NEST_RADIUS
	draw_circle(c, rad * 0.9, Color(0.85, 0.73, 0.61, nest_completion() / 200.0))
	draw_arc(c, rad, 0.0, TAU, 48, Color("c9a7b8"), 3.0)
	if tier >= 1:
		draw_circle(c, rad * 0.9, Color("d9b99b"))
	if tier >= 2:
		draw_circle(c, rad * 0.62, Color("f6c9d8"))
	if tier >= 3:
		draw_arc(c + Vector2(0, -4), rad * 0.95, PI, TAU, 32, Config.COL_LAVENDER, 8.0)
	if tier >= 4:
		for i in 6:
			var a := TAU * i / 6.0 + time * 0.5
			draw_circle(c + Vector2(cos(a), sin(a)) * (rad + 14.0), 6.0, Color("ff9fc0"))

func _draw_post(p: Dictionary) -> void:
	var pos: Vector2 = p["pos"]
	if p["marked"]:
		var pulse := 0.5 + 0.5 * sin(time * 3.0)
		draw_circle(pos, 22.0 + 4.0 * pulse, Color(1.0, 0.65, 0.8, 0.25))
	draw_rect(Rect2(pos.x - 4, pos.y - 14, 8, 30), Color("c9a98f"))
	draw_circle(pos + Vector2(0, -16), 7.0, Config.COL_PINK if p["marked"] else Color("e6d6cc"))

func _draw_scent() -> void:
	var rng_d := scent_range()
	var pp: Vector2 = player.position
	draw_arc(pp, rng_d, 0.0, TAU, 64, Color(1.0, 0.7, 0.85, 0.3), 2.0)
	for i in scent_trail.size():
		var pt := scent_trail[i]
		var d := pt.distance_to(pp)
		if d > rng_d:
			continue
		var fade := 1.0 - d / rng_d
		var pulse := 0.75 + 0.25 * sin(time * 3.0 + i * 0.5)
		draw_circle(pt, 14.0 * pulse, Color(1.0, 0.75, 0.9, 0.22 * fade + 0.05))
		draw_circle(pt, 6.0, Color(1.0, 0.6, 0.8, 0.35 + 0.55 * fade))
