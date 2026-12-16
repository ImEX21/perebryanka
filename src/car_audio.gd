extends Node3D

const MOTOR := preload("res://audio/car/motor.res")
const ROLL := preload("res://audio/car/roll.res")
const HITS := {
	"impact": preload("res://audio/car/impact.res"),
	"metal": preload("res://audio/car/metal.res"),
	"glass": preload("res://audio/car/glass.res"),
	"wood": preload("res://audio/car/wood.res"),
	"body": preload("res://audio/car/body.res"),
	"skid": preload("res://audio/car/skid.res"),
	"blast": preload("res://audio/car/blast.res"),
	"tire": preload("res://audio/tire.res")
}

var motor: AudioStreamPlayer3D
var roll: AudioStreamPlayer3D
var cooldowns: Dictionary = {}

func _ready() -> void:
	motor = voice(MOTOR, 43.0, 4.4)
	motor.position = Vector3(0, 0.55, -1.35)
	motor.volume_db = -38.0
	roll = voice(ROLL, 37.0, 3.4)
	roll.position = Vector3(0, 0.20, 0.28)
	roll.volume_db = -43.0

func voice(stream: AudioStream, reach: float, source_size: float) -> AudioStreamPlayer3D:
	var sound := AudioStreamPlayer3D.new()
	sound.stream = stream
	sound.max_distance = reach
	sound.unit_size = source_size
	add_child(sound)
	return sound

func mix_running(delta: float, on: bool, speed: float, effort: float, nearby: bool) -> void:
	set_running(motor, on and nearby)
	set_running(roll, nearby and speed > 1.9)
	if motor.playing:
		var gear_span := fmod(speed * 0.095, 0.64)
		var pitch := 0.84 + gear_span + effort * 0.48
		motor.pitch_scale = lerpf(motor.pitch_scale, pitch, 1.0 - exp(-delta * 5.8))
		motor.volume_db = lerpf(motor.volume_db, -24.0 + effort * 8.0 + minf(speed * 0.14, 3.0), minf(1.0, delta * 7.0))
	if roll.playing:
		roll.pitch_scale = clampf(0.67 + speed * 0.036, 0.70, 1.78)
		roll.volume_db = lerpf(roll.volume_db, -39.0 + minf(speed * 0.82, 20.0), minf(1.0, delta * 8.0))

func set_running(sound: AudioStreamPlayer3D, enabled: bool) -> void:
	if enabled and not sound.playing:
		sound.play()
	elif not enabled and sound.playing:
		sound.stop()

func play_event(cue: String, at: Vector3, intensity: float) -> void:
	var now := Time.get_ticks_msec()
	if now - int(cooldowns.get(cue, -1000)) < (440 if cue == "skid" else 135):
		return
	cooldowns[cue] = now
	var reach := 116.0 if cue == "blast" else (62.0 if cue == "glass" else 46.0)
	var sound := voice(HITS[cue], reach, 12.0 if cue == "blast" else 5.0)
	sound.top_level = true
	sound.global_position = at
	sound.volume_db = -1.5 if cue == "blast" else lerpf(-24.0, -5.5, clampf(intensity / 24.0, 0.0, 1.0))
	sound.pitch_scale = randf_range(0.91, 1.08)
	sound.finished.connect(sound.queue_free)
	sound.play()
