extends Node

const SynthLib = preload("res://scripts/synth.gd")

var _click: AudioStreamPlayer
var _beep: AudioStreamPlayer
var _burst: AudioStreamPlayer

func _ready() -> void:
	_click = _make(SynthLib.click())
	_beep = _make(SynthLib.beep())
	_burst = _make(SynthLib.static_burst())

func click() -> void:
	_play(_click, -6.0)

func beep() -> void:
	_play(_beep, -8.0)

func burst() -> void:
	_play(_burst, -4.0)

func _make(stream: AudioStream) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.bus = "Master"
	add_child(player)
	return player

func _play(player: AudioStreamPlayer, db: float) -> void:
	if player == null:
		return
	var vol := float(Settings.get_value("audio", "ui", 0.55))
	if vol <= 0.001:
		return
	player.volume_db = db + linear_to_db(vol)
	player.play()
