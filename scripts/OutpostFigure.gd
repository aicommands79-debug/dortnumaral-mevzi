class_name OutpostFigure
extends Node3D

const GUARD := preload("res://assets/runtime/characters/Guard.glb")
const Creature := preload("res://assets/runtime/characters/CreatureRig.gd")

var _guard_player: AnimationPlayer
var _creature: Creature
var _last_pose_position: Vector3
var _moving := false


func build(human: bool, hidden_detail := false, apex := false) -> void:
	_last_pose_position = position
	if human:
		var guard := GUARD.instantiate() as Node3D
		add_child(guard)
		guard.rotation.y = PI
		_guard_player = guard.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if _guard_player != null:
			for clip in [&"Idle_Neutral", &"Walk"]:
				if _guard_player.has_animation(clip):
					_guard_player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
			_guard_player.play(&"Idle_Neutral")
		return
	_creature = Creature.new()
	add_child(_creature)
	var form := Creature.Form.CONTACT
	if apex:
		form = Creature.Form.APEX
	elif hidden_detail:
		form = Creature.Form.PERCHED
	_creature.build(form, 2 if hidden_detail else 1)
	if apex:
		scale = Vector3(1.19, 1.52, 1.13)
	elif hidden_detail:
		scale = Vector3(0.78, 1.10, 0.86)
	else:
		scale = Vector3(0.83, 1.04, 0.95)


func sway(t: float, amount: float) -> void:
	if _guard_player != null:
		var moved := position.distance_squared_to(_last_pose_position) > 0.000008
		_last_pose_position = position
		if moved != _moving:
			_moving = moved
			_guard_player.play(&"Walk" if moved else &"Idle_Neutral", 0.23, 0.71 if moved else 0.83)
		return
	if _creature == null:
		return
	var sway_value := sin(t) * amount
	_creature.rotation.z = sin(t * 0.42) * amount * 0.17
	_creature.head.rotation.z = -0.12 + sin(t * 0.62) * amount * 0.24
	if _creature.form == Creature.Form.PERCHED:
		_creature.arms[0].rotation.x = -1.07 + sway_value * 0.31
		_creature.arms[1].rotation.x = -0.71 - sway_value * 0.25
		return
	if _creature.form == Creature.Form.APEX:
		_creature.head.rotation.y = sin(t * 0.10) * 0.19
		_creature.arms[0].rotation.x = -0.19 + sway_value * 0.20
		_creature.arms[1].rotation.x = 0.12 - sway_value * 0.17
		return
	_creature.arms[0].rotation.x = -0.12 - sway_value
	_creature.arms[1].rotation.x = 0.035 + sway_value * 0.8
	_creature.legs[0].rotation.x = sway_value * 0.55
	_creature.legs[1].rotation.x = -sway_value * 0.65
