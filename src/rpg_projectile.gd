extends "res://frag_grenade.gd"
var detonated:=false
var explosion_started:=false
func _ready() -> void:
	collision_layer=16
	collision_mask=1|2|8|16|32
	mass=0.3
	gravity_scale=0.0
	continuous_cd=true
	contact_monitor=true
	max_contacts_reported=1
	fuse=4.0
	var shape:=CollisionShape3D.new()
	var capsule:=SphereShape3D.new()
	capsule.radius=0.05
	shape.shape=capsule
	add_child(shape)
	var mesh:=MeshInstance3D.new()
	var body:=CapsuleMesh.new()
	body.radius=0.045
	body.height=0.30
	mesh.mesh=body
	mesh.rotation.x=PI*0.5
	var color:=StandardMaterial3D.new()
	color.albedo_color=Color("#626c4c")
	mesh.material_override=color
	add_child(mesh)
	body_entered.connect(_on_impact)

func _on_impact(_body:Node) -> void:
	if detonated:return
	detonated=true
	call_deferred("detonate")

func detonate() -> void:
	if explosion_started:return
	explosion_started=true
	super.detonate()
