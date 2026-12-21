extends Node
## Background music. Browsers block sound until the player interacts, so playback starts on the
## first key press or click (fades in). M toggles mute.

const Config = preload("res://scripts/config.gd")
const TRACK = preload("res://assets/audio/weary_travelers_rest.ogg")

var player: AudioStreamPlayer
var started := false
var muted := false

func _ready() -> void:
	var stream: AudioStreamOggVorbis = TRACK.duplicate()
	stream.loop = true
	player = AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = -80.0
	add_child(player)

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
	player.play()
	_fade_to(Config.MUSIC_VOLUME_DB if not muted else -80.0, 2.5)

func toggle_mute() -> void:
	muted = not muted
	_fade_to(-80.0 if muted else Config.MUSIC_VOLUME_DB, 0.4)

func _fade_to(db: float, seconds: float) -> void:
	var tw := create_tween()
	tw.tween_property(player, "volume_db", db, seconds)
