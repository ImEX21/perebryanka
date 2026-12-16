extends "res://item_model.gd"

var chuck: MeshInstance3D
var bit: Node3D
var sound: AudioStreamPlayer3D

func _ready() -> void:
	var casing := cylinder(0.112,0.27,Vector3(0,0,0.045),"#c08c32")
	casing.rotation.x = PI*0.5
	casing.scale.z = 0.84
	var back := round_part(0.113,0.10,Vector3(0,0,0.157),"#9c702e",Vector3(1,1.65,0.36))
	back.rotation.z = PI*0.5
	box(Vector3(0.13,0.018,0.17),Vector3(0,0.094,0.033),"#e2af4a")
	box(Vector3(0.11,0.105,0.14),Vector3(0,0,-0.112),"#515b5c")
	box(Vector3(0.097,0.19,0.074),Vector3(0,-0.139,0.13),"#2b3635").rotation.x=-0.16
	box(Vector3(0.058,0.045,0.031),Vector3(0,-0.095,0.074),"#cf9b43")
	box(Vector3(0.149,0.07,0.14),Vector3(0,-0.243,0.17),"#384443")
	box(Vector3(0.15,0.019,0.14),Vector3(0,-0.269,0.17),"#ad7931")
	for side in [-1,1]:
		for index in 5:
			box(Vector3(0.009,0.038,0.008),Vector3(side*0.107,0.03,0.035+index*0.022),"#3e453e").rotation.x=0.25
	chuck = cylinder(0.059,0.10,Vector3(0,0,-0.204),"#3c4546",0.48)
	chuck.rotation.x=PI*0.5
	cylinder(0.061,0.013,Vector3(0,0,-0.24),"#9caaa8",0.52).rotation.x=PI*0.5
	bit = Node3D.new()
	add_child(bit)
	bit.position.z = -0.25
	var core := cylinder(0.013,0.26,Vector3(0,0,-0.13),"#899493",0.64)
	core.rotation.x=PI*0.5
	core.reparent(bit,false)
	for index in 18:
		var angle := index*0.88
		var flute := box(Vector3(0.022,0.006,0.021),Vector3(cos(angle)*0.012,sin(angle)*0.012,-0.018-index*0.013),"#b9bfba")
		flute.rotation.z = angle
		flute.reparent(bit,false)
	sound = AudioStreamPlayer3D.new()
	sound.stream = motor_loop()
	sound.unit_size = 1.4
	sound.max_distance = 15
	sound.volume_db = -15
	add_child(sound)
	visibility_changed.connect(sync_sound)

func animate(elapsed: float) -> void:
	bit.rotation.z = elapsed*42.0
	position.x = 0.44+sin(elapsed*77.0)*0.006

func sync_sound() -> void:
	if visible:
		sound.play()
	else:
		sound.stop()

func motor_loop() -> AudioStreamWAV:
	const RATE := 16000
	var pcm := PackedByteArray()
	pcm.resize(RATE*2)
	for sample in RATE:
		var t := float(sample)/RATE
		var buzz := (sin(t*TAU*123.0)*0.20+sin(t*TAU*369.0)*0.11+sin(t*TAU*615.0)*0.056)*(0.82+0.18*sin(t*TAU*21.0))
		pcm.encode_s16(sample*2,roundi(buzz*32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = RATE
	stream.data = pcm
	return stream
