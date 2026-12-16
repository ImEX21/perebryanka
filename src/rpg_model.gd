extends "res://item_model.gd"

var round_display: Node3D

func _ready() -> void:
	var gear := preload("res://gear_mesh.gd")
	gear.attach(self,"rpg")
	round_display = gear.attach(self,"round")

func show_round(loaded: bool) -> void:
	round_display.visible = loaded
