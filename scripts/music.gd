extends Node
## Background music. Browsers block sound until the player interacts, so playback starts on the
## first key press or click (fades in). M toggles mute. Two looping tracks cross-fade:
## "main" (everywhere), "shop" (while the trader's menu is open) and "dark" (tense moments).

const Config = preload("res://scripts/config.gd")
const TRACKS = {
	"main": preload("res://assets/audio/weary_travelers_rest.ogg"),
	"shop": preload("res://assets/audio/tavern_swagger.ogg"),
	"dark": preload("res://assets/audio/funeral_procession.ogg"),   # for tense / dark moments
}
const FADE_SECONDS = 1.2

var players := {}
var context := "main"
var started := false
var muted := false

func _ready() -> void:
	for k in TRACKS:
		var stream: AudioStreamOggVorbis = TRACKS[k].duplicate()
		stream.loop = true
		var p := AudioStreamPlayer.new()
		p.stream = stream
		p.volume_db = -80.0
		add_child(p)
		players[k] = p

func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	var click := event as InputEventMouseButton
	var pressed: bool = (key != null and key.pressed and not key.echo) or (click != null and click.pressed)
	if not pressed:
		return
	if not started:
		start()
	if key != null and key.keycode == KEY_M:
		toggle_mute()

func start() -> void:
	if started:
		return
	started = true
	for k in players:
		players[k].play()          # both run in step; only the active one is audible
	_apply(2.5)

func set_context(c: String) -> void:
	if c == context or not TRACKS.has(c):
		return
	context = c
	if started:
		_apply(FADE_SECONDS)

func toggle_mute() -> void:
	muted = not muted
	_apply(0.4)

func _apply(seconds: float) -> void:
	for k in players:
		var db := -80.0 if (muted or k != context) else Config.MUSIC_VOLUME_DB
		var tw := create_tween()
		tw.tween_property(players[k], "volume_db", db, seconds)
