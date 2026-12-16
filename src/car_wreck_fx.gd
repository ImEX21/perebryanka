extends Node3D

static var puff: ImageTexture
var haze: CPUParticles3D
var smoke: CPUParticles3D
var fire: CPUParticles3D
var damage_stage := 0
var effects_near := true
var distance_timer := 0.0

func _ready() -> void:
	if puff == null:
		var noise:Image=preload("res://city_noise.res").get_image()
		var image:=Image.create_empty(96,96,false,Image.FORMAT_RGBA8)
		for y in 96:
			for x in 96:
				var p:=(Vector2(x,y)+Vector2(0.5,0.5))/48.0-Vector2.ONE
				var n:=noise.get_pixel(x*2,y*2)
				var turbulence:=n.r*0.55+n.g*0.36+n.b*0.09
				var alpha:=(1.0-smoothstep(0.16,1.0,p.length()))*smoothstep(0.18,0.64,turbulence+0.12)
				var tint:=0.55+turbulence*0.85
				image.set_pixel(x,y,Color(tint,tint,tint,alpha))
		image.generate_mipmaps()
		puff = ImageTexture.create_from_image(image)
	haze = plume(8, 1.24, 0.59, Color(0.52, 0.51, 0.48, 0.43), Color(0.22, 0.23, 0.23, 0.12), false)
	smoke = plume(10, 1.82, 0.96, Color(0.23, 0.22, 0.21, 0.67), Color(0.07, 0.08, 0.08, 0.22), false)
	fire = plume(9, 0.58, 0.68, Color(1.0, 0.82, 0.29, 0.89), Color(0.95, 0.23, 0.035, 0.40), true)

func set_damage(stage: int) -> void:
	damage_stage = stage
	refresh_emitters()

func refresh_emitters() -> void:
	haze.emitting = effects_near and damage_stage == 1
	smoke.emitting = effects_near and damage_stage >= 2
	fire.emitting = effects_near and damage_stage >= 3

func _process(delta: float) -> void:
	distance_timer -= delta
	if distance_timer > 0.0:
		return
	distance_timer = 0.4
	var camera := get_viewport().get_camera_3d()
	if not is_instance_valid(camera):
		return
	var threshold := 68.0 if effects_near else 58.0
	var nearby := global_position.distance_squared_to(camera.global_position) < threshold*threshold
	if nearby != effects_near:
		effects_near = nearby
		refresh_emitters()

func plume(count: int, lifetime: float, size: float, near_color: Color, far_color: Color, bright: bool) -> CPUParticles3D:
	var emitter := CPUParticles3D.new()
	emitter.emitting = false
	emitter.amount = count
	emitter.lifetime = lifetime
	emitter.local_coords = false
	emitter.direction = Vector3(0, 1.0, 0.23).normalized()
	emitter.spread = 27.0 if bright else 18.0
	emitter.gravity = Vector3(0, 0.15 if bright else 0.43, 0.35)
	emitter.initial_velocity_min = 0.72 if bright else 0.45
	emitter.initial_velocity_max = 2.45 if bright else 1.22
	emitter.scale_amount_min = 0.57
	emitter.scale_amount_max = 1.36
	emitter.angular_velocity_min = -22.0
	emitter.angular_velocity_max = 21.0
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.45))
	curve.add_point(Vector2(0.24, 0.87))
	curve.add_point(Vector2(1, 1))
	emitter.scale_amount_curve = curve
	emitter.mesh = sprite(size, bright)
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.30, 1.0])
	ramp.colors = PackedColorArray([Color(near_color, 0.13), near_color, Color(far_color, 0.0)])
	emitter.color_ramp = ramp
	emitter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(emitter)
	return emitter

func sprite(size: float, bright: bool) -> QuadMesh:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = puff
	if bright:
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var mesh := QuadMesh.new()
	mesh.size = Vector2.ONE * size
	mesh.material = material
	return mesh

func burst() -> void:
	var camera:=get_viewport().get_camera_3d()
	var distance:=camera.global_position.distance_squared_to(global_position) if camera else INF
	if distance>120.0*120.0:return
	if distance<48.0*48.0:
		debris(true)
		debris(false)
	burst_puffs(true)
	burst_puffs(false)
	var flash := OmniLight3D.new()
	flash.light_color = Color("#ffb45f")
	flash.light_energy = 9.0
	flash.omni_range = 11.0
	flash.shadow_enabled = false
	add_child(flash)
	var fade := flash.create_tween()
	fade.tween_property(flash, "light_energy", 0.0, 0.38).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	fade.tween_callback(flash.queue_free)

func debris(sparks:bool) -> void:
	var bits:=plume(35 if sparks else 14,1.12 if sparks else 1.65,0.085 if sparks else 1.45,
		Color(3.0,1.85,0.43,1) if sparks else Color(0.42,0.355,0.29,0.44),Color(1,0.2,0.035) if sparks else Color(0.27,0.25,0.22),sparks)
	bits.one_shot=true
	bits.explosiveness=1.0
	bits.direction=Vector3.UP
	bits.spread=76 if sparks else 180
	bits.flatness=0.0 if sparks else 1.0
	bits.initial_velocity_min=4.5 if sparks else 1.6
	bits.initial_velocity_max=15.0 if sparks else 5.4
	bits.gravity=Vector3.DOWN*16.5 if sparks else Vector3.UP*0.12
	bits.position.y=0.12 if sparks else -0.5
	if not sparks:
		bits.direction=Vector3.RIGHT
		bits.damping_min=1.0
		bits.damping_max=2.1
		bits.emission_shape=CPUParticles3D.EMISSION_SHAPE_SPHERE
		bits.emission_sphere_radius=0.54
	bits.finished.connect(bits.queue_free)
	bits.emitting=true

func burst_puffs(bright: bool) -> void:
	var emitter := plume(22 if bright else 20, 0.78 if bright else 2.45, 1.85 if bright else 2.6,
		Color(1, 0.44, 0.11, 0.54) if bright else Color(0.22, 0.21, 0.19, 0.74),
		Color(0.91, 0.17, 0.045, 0.0) if bright else Color(0.09, 0.08, 0.075, 0), bright)
	emitter.one_shot = true
	emitter.explosiveness = 1.0
	emitter.direction = Vector3.UP
	emitter.spread = 108.0 if bright else 83.0
	emitter.initial_velocity_min = 2.0
	emitter.initial_velocity_max = 8.0 if bright else 4.5
	if bright:
		emitter.color_ramp.offsets=PackedFloat32Array([0.0,0.11,0.55,1])
		emitter.color_ramp.colors=PackedColorArray([Color(2.6,2.1,1.55,0.94),Color(1.7,0.82,0.18,0.96),Color(1,0.19,0.018,0.68),Color(0.42,0.07,0.01,0)])
	emitter.gravity=Vector3.UP*(1.9 if bright else 0.96)
	emitter.damping_min=2.0
	emitter.damping_max=4.5
	emitter.finished.connect(emitter.queue_free)
	emitter.emitting = true
