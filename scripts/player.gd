extends Node2D
## Player: smooth WASD / arrow movement inside the territory. The character starts
## uncategorised (no Alpha/Beta/Omega traits), so it is drawn in a neutral lavender-grey.

const Config = preload("res://scripts/config.gd")

const SHEET = preload("res://assets/player/player_sheet.png")
const CELL = Vector2(70, 110)        # one sprite cell in the sheet
const DRAW_SCALE = 0.85              # on-screen size relative to the sheet cell
const WALK_FRAME_SECONDS = 0.16
# Sheet layout: columns = front(down), back(up), left, right; row 0 = standing, row 1 = walking.

# Short action animations played on E. Each action has its own frames, per-frame seconds
# and horizontal anchor (the body centre inside the frame).
const CHOP_HIT_SECONDS = 0.39        # when the axe lands in the "chop" animation
const SNAP_SECONDS = 0.1             # time to step into position beside a tree
const ACTIONS = {
	# Tree chop: ready -> wind-up -> raise -> high -> swing -> strike -> recoil (poses face left; mirrored for the other side)
	"chop": {"anchor": 45.6, "frames": [
		preload("res://assets/player/chop/ready.png"), preload("res://assets/player/chop/windup.png"),
		preload("res://assets/player/chop/raise.png"), preload("res://assets/player/chop/high.png"),
		preload("res://assets/player/chop/swing.png"), preload("res://assets/player/chop/strike.png"),
		preload("res://assets/player/chop/recoil.png")],
		"times": [0.07, 0.08, 0.08, 0.09, 0.07, 0.10, 0.13]},
	# Final chop: same swing, then crouch to pick up the logs and carry them
	"chop_last": {"anchor": 45.6, "frames": [
		preload("res://assets/player/chop/ready.png"), preload("res://assets/player/chop/windup.png"),
		preload("res://assets/player/chop/raise.png"), preload("res://assets/player/chop/high.png"),
		preload("res://assets/player/chop/swing.png"), preload("res://assets/player/chop/strike.png"),
		preload("res://assets/player/chop/recoil.png"), preload("res://assets/player/chop/idle_axe.png"),
		preload("res://assets/player/chop/crouch_logs.png"), preload("res://assets/player/chop/hold_logs_a.png"),
		preload("res://assets/player/chop/hold_logs_b.png")],
		"times": [0.07, 0.08, 0.08, 0.09, 0.07, 0.10, 0.13, 0.45, 0.20, 0.22, 0.22]},
	"pick": {"anchor": 40.5, "frames": [
		preload("res://assets/player/actions/bend.png"), preload("res://assets/player/actions/gather.png"),
		preload("res://assets/player/actions/pickup.png"), preload("res://assets/player/actions/stand.png"),
		preload("res://assets/player/actions/hold_foliage.png")],
		"times": [0.13, 0.13, 0.13, 0.13, 0.13]},
	"plant": {"anchor": 40.5, "frames": [
		preload("res://assets/player/actions/kneel.png"), preload("res://assets/player/actions/plant_seeds.png"),
		preload("res://assets/player/actions/cover_soil.png"), preload("res://assets/player/actions/planted.png")],
		"times": [0.13, 0.13, 0.13, 0.13]},
	"harvest": {"anchor": 40.5, "frames": [
		preload("res://assets/player/actions/bend.png"), preload("res://assets/player/actions/pickup.png"),
		preload("res://assets/player/actions/stand.png"), preload("res://assets/player/actions/hold_foliage.png")],
		"times": [0.13, 0.13, 0.13, 0.13]},
}

var action := {}
var action_time := 0.0
var action_flip := false
var snap_from := Vector2.ZERO
var snap_to := Vector2.INF
var bounds := Rect2()
var blockers: Array = []    # Rect2s the player cannot walk into (e.g. the shop)
var frozen := false         # true while a menu is open
var facing := Vector2.DOWN
var moving := false
var walk_time := 0.0

func play_action(action_name: String, flip: bool = false, snap: Vector2 = Vector2.INF) -> void:
	action = ACTIONS[action_name]
	action_time = 0.0
	action_flip = flip
	snap_from = position
	snap_to = snap

func is_acting() -> bool:
	return not action.is_empty()

func finish_action() -> void:
	action = {}

func _action_total() -> float:
	var t := 0.0
	for x in action["times"]:
		t += x
	return t

func _action_frame_index() -> int:
	var t := 0.0
	var times: Array = action["times"]
	for i in times.size():
		t += times[i]
		if action_time < t:
			return i
	return times.size() - 1

func _clamp_to_bounds() -> void:
	if bounds.size != Vector2.ZERO:
		position = Vector2(
			clampf(position.x, bounds.position.x, bounds.end.x),
			clampf(position.y, bounds.position.y, bounds.end.y))

func _process(delta: float) -> void:
	if is_acting():
		action_time += delta
		if snap_to != Vector2.INF:
			position = snap_from.lerp(snap_to, clampf(action_time / SNAP_SECONDS, 0.0, 1.0))
			_clamp_to_bounds()
		if action_time >= _action_total():
			finish_action()
		moving = false
		queue_redraw()
		return
	if frozen:
		moving = false
		queue_redraw()
		return
	var dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		dir.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		dir.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		dir.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		dir.y += 1.0
	moving = dir != Vector2.ZERO
	if moving:
		dir = dir.normalized()
		facing = dir
		walk_time += delta
		var before := position
		var step := dir * Config.PLAYER_SPEED * delta
		position = before + step
		if _blocked(position):
			if not _blocked(before + Vector2(step.x, 0.0)):
				position = before + Vector2(step.x, 0.0)
			elif not _blocked(before + Vector2(0.0, step.y)):
				position = before + Vector2(0.0, step.y)
			else:
				position = before
	_clamp_to_bounds()
	queue_redraw()

func _blocked(p: Vector2) -> bool:
	for b in blockers:
		if (b as Rect2).has_point(p):
			return true
	return false

func _direction_column() -> int:
	if absf(facing.x) > absf(facing.y):
		return 2 if facing.x < 0.0 else 3
	return 1 if facing.y < 0.0 else 0

func _draw() -> void:
	var r: float = Config.PLAYER_RADIUS
	# soft ground shadow
	draw_set_transform(Vector2(0, r - 2.0), 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, r * 1.1, Color(0.35, 0.29, 0.4, 0.22))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if is_acting():
		var frames: Array = action["frames"]
		var frame: Texture2D = frames[_action_frame_index()]
		if action_flip:
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1.0, 1.0))
		draw_texture(frame, Vector2(-float(action["anchor"]), r - frame.get_size().y + 1.0))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	# sprite: standing frame when still, alternate standing/walking frames when moving
	var row := 0
	if moving and int(walk_time / WALK_FRAME_SECONDS) % 2 == 1:
		row = 1
	var src := Rect2(Vector2(_direction_column() * CELL.x, row * CELL.y), CELL)
	var size := CELL * DRAW_SCALE
	var bob := -1.5 if (moving and row == 1) else 0.0
	draw_texture_rect_region(SHEET, Rect2(Vector2(-size.x / 2.0, r - size.y + bob), size), src)
