extends "res://civic_building.gd"

func _ready() -> void:
	walls = StaticBody3D.new()
	add_child(walls)
	part(Vector3(0,1.08,0),Vector3(1.24,2.16,0.84),"#173642",true)
	part(Vector3(0,0.09,0),Vector3(1.36,0.18,0.93),"#435663")
	part(Vector3(0,1.08,0.43),Vector3(1.08,1.68,0.05),"#c1cdc8")
	part(Vector3(0,1.44,0.47),Vector3(0.86,0.58,0.05),"#173642")
	part(Vector3(0,1.44,0.5),Vector3(0.76,0.49,0.02),"#147362")
	title(Vector3(0,1.44,0.52),"ФОРУМ",0.0026)
	part(Vector3(0,1.07,0.56),Vector3(1.04,0.09,0.3),"#435663")
	part(Vector3(0,0.77,0.47),Vector3(0.61,0.09,0.045),"#173642")
	part(Vector3(0.35,1.02,0.47),Vector3(0.24,0.04,0.06),"#81e1b5")
	for i in 12:
		part(Vector3(-0.2+(i%3)*0.064,1.125,0.49+floorf(i/3.0)*0.055),Vector3(0.05,0.025,0.038),"#c1cdc8")
	part(Vector3(0,2.21,0.17),Vector3(1.42,0.38,1.24),"#147362")
	title(Vector3(0,2.21,0.81),"БАНКОМАТ",0.0039)
	batch_fixed_parts()
	for child in get_children():
		if child is GeometryInstance3D: child.visibility_range_end = 105.0
