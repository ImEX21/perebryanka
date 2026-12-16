extends Node3D

const Gear = preload("res://gear_mesh.gd")
var magazine: MeshInstance3D
var body: MeshInstance3D
var variant := "rifle"

func _ready() -> void:
	body = Gear.attach(self,variant)
	magazine = Gear.attach(self,variant+"_pack")
	set_reload(0.0)

func set_variant(ak:bool, heavy:=false) -> void:
	var next := "machine_gun" if heavy else ("ak" if ak else "rifle")
	if next == variant: return
	variant = next
	if body:
		body.mesh = Gear.model(variant)
		magazine.mesh = Gear.model(variant+"_pack")

func set_reload(amount:float) -> void:
	if is_instance_valid(magazine):
		magazine.position = Vector3(0,-0.10-0.15*amount,-0.08+0.035*amount)
		magazine.rotation.x = 0.15*amount
