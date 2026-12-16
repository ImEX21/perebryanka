extends Node3D

const Walker=preload("res://pedestrian.gd")
const COLORS:=["#9c3836","#526d9c","#4d7450"]
const TARGETS:=[Vector3(120,0,120),Vector3(-250,0,-170),Vector3(320,0,-340)]
var city:Node3D
var groups:Array[Dictionary]=[]
var timer:=0.0

func configure(world:Node3D) -> void:
	city=world
	for i in TARGETS.size():
		var target:Vector3=city.player.home+TARGETS[i]
		var best:=-1
		var dist:=INF
		for node in city.crowd.sectors.values():
			for id in node:
				var d:float=city.crowd.nodes[id].distance_squared_to(target)
				if d<dist:
					dist=d
					best=id
		if best>=0:groups.append({"node":best,"anchor":city.crowd.nodes[best],"members":[],"hostile":false,"color":COLORS[i],"id":i})

func _physics_process(delta:float) -> void:
	if not is_instance_valid(city) or not city.player.active:return
	timer-=delta
	if timer>0:return
	timer=0.65
	for group in groups:
		var d:float=group.anchor.distance_to(city.player.global_position)
		if group.members.is_empty() and d<90.0:spawn_group(group)
		if d>145.0 and not group.members.is_empty():
			var remaining=[]
			for member in group.members:
				if not is_instance_valid(member):continue
				if member.dead or is_instance_valid(member.ragdoll) or member.recovery_age>=0.0:
					remaining.append(member)
				else:
					city.crowd.agents.erase(member)
					member.queue_free()
			group.members=remaining
		if group.hostile:
			for member in group.members:
				if not is_instance_valid(member) or member.dead or is_instance_valid(member.ragdoll) or member.recovery_age>=0.0:continue
				if member.global_position.distance_squared_to(city.player.global_position)<32.0*32.0 and city.police.visible_between(member.global_position+Vector3.UP*1.4,city.player.global_position+Vector3.UP,member,city.player):
					engage(member)

func spawn_group(group:Dictionary) -> void:
	var node:int=group.node
	var base:Vector3=group.anchor
	for i in 3:
		var at:Vector3=base+Vector3((i-1)*1.25,0,0.6 if i==1 else 0)
		if not city.crowd.can_spawn_at(at,city.get_world_3d().direct_space_state):continue
		var style:Dictionary=city.crowd.random_style()
		style.jacket=group.color
		style.trim=group.color
		var member:Walker=city.crowd.spawn_agent(node,at,style)
		member.set_meta("gang",group.id)
		member.on_shift=i<2
		member.injured.connect(member_attacked.bind(group.id))
		group.members.append(member)

func member_attacked(source:Vector3,id:int) -> void:
	if source.distance_squared_to(city.player.global_position)>16.0:return
	for group in groups:
		if group.id!=id:continue
		group.hostile=true
		for member in group.members:
			if is_instance_valid(member) and not member.dead and not is_instance_valid(member.ragdoll) and member.global_position.distance_squared_to(source)<35.0*35.0:engage(member)

func engage(member:Walker) -> void:
	if not city.player.active or city.player.health<=0:return
	if member.reaction==Walker.Reaction.DEFEND and member.threat_actor==city.player:return
	member.on_shift=false
	member.fear=0.0
	member.threat_actor=city.player
	member.threat=city.player.global_position
	member.threat_response=Walker.Response.FIGHT
	member.arms=Walker.Arms.FISTS
	member.reaction=Walker.Reaction.TURN
	member.reaction_age=0.0
	member.threatened_for=35.0
	member.set_meta("persistent_enemy",city.player)
