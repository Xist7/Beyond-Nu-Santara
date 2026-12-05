extends CharacterBody2D

@export var beam_scene: PackedScene
@export var player: CharacterBody2D
@export var beam_warning_time: float = 0.8

@onready var attack_origin: Marker2D = $AttackOrigin
@onready var beam_warning: Line2D = $BeamWarning


var is_attacking: bool = false

func _ready() -> void:
	$BeamAttackTimer.timeout.connect(perform_beam_attack)

func shoot_beam() -> void:
	if beam_scene == null or player == null:
		return

	var beam = beam_scene.instantiate()

	get_tree().current_scene.add_child(beam)

	beam.global_position = attack_origin.global_position

	if player.global_position.x < global_position.x:
		beam.direction = Vector2.LEFT
		beam.scale.x = -1
	else:
		beam.direction = Vector2.RIGHT
		

func perform_beam_attack() -> void:
	if is_attacking:
		return

	is_attacking = true

	beam_warning.visible = true

	await get_tree().create_timer(beam_warning_time).timeout

	beam_warning.visible = false

	shoot_beam()

	is_attacking = false
