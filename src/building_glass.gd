extends StaticBody3D

var broken := false

func break_glass() -> void:
	if broken:return
	broken=true
	var sound:=AudioStreamPlayer3D.new()
	sound.stream=preload("res://audio/car/glass.res")
	sound.unit_size=8.0
	sound.max_distance=38.0
	add_child(sound)
	sound.finished.connect(sound.queue_free)
	sound.play()
	visible=false
	set_deferred("collision_layer",0)
	set_deferred("collision_mask",0)
	for child in get_children():
		if child is CollisionShape3D:child.set_deferred("disabled",true)
