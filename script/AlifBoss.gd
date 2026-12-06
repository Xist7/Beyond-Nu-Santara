extends CharacterBody2D

@export var beam_scene: PackedScene
@export var player: CharacterBody2D
@export var beam_warning_time: float = 0.8
@export_group("Movement")
@export var chase_speed: float = 100.0
@export var acceleration: float = 500.0
@export var stop_distance: float = 80.0
@export var mark_scene: PackedScene
@export var ground_wave_scene: PackedScene
@export var jump_velocity: float = -400.0
@export var platform_height_threshold: float = 60.0


@onready var attack_origin: Marker2D = $AttackOrigin
@onready var beam_warning: Line2D = $BeamWarning
@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D


var is_attacking: bool = false

func _ready() -> void:
	$BeamAttackTimer.timeout.connect(perform_beam_attack)
	perform_mark_attack()
	perform_ground_wave_attack()

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta

	if player != null:
		var distance_x = abs(player.global_position.x - global_position.x)
		var direction = sign(player.global_position.x - global_position.x)

		if is_on_floor() and player.global_position.y < global_position.y - platform_height_threshold:
			velocity.y = jump_velocity
			if distance_x > stop_distance:
				velocity.x = direction * chase_speed

		if distance_x > stop_distance:
			velocity.x = move_toward(velocity.x, direction * chase_speed, acceleration * delta)
		else:
			velocity.x = move_toward(velocity.x, 0.0, acceleration * delta)

		if direction != 0:
			animated_sprite.flip_h = direction < 0
			
	else:
		velocity.x = move_toward(velocity.x, 0.0, acceleration * delta)

	move_and_slide()

	if not is_on_floor():
		animated_sprite.play("Jump")
	elif abs(velocity.x) > 5:
		animated_sprite.play("Walk")
	else:
		animated_sprite.play("Idle")


func shoot_beam() -> void:
	if beam_scene == null or player == null:
		return

	var beam = beam_scene.instantiate()

	get_tree().current_scene.add_child(beam)

	var direction = sign(player.global_position.x - global_position.x)

	if direction == 0:
		direction = 1

	attack_origin.position.x = 40 * direction
	beam.global_position = attack_origin.global_position

	beam.direction = Vector2(direction, 0)
	beam.scale.x = direction


func perform_beam_attack() -> void:
	if is_attacking or player == null:
		return

	is_attacking = true

	var direction = sign(player.global_position.x - global_position.x)

	if direction == 0:
		direction = 1

	attack_origin.position.x = 40 * direction
	beam_warning.scale.x = direction
	beam_warning.visible = true

	await get_tree().create_timer(beam_warning_time).timeout

	beam_warning.visible = false

	if is_inside_tree():
		shoot_beam()

	is_attacking = false

func perform_mark_attack() -> void:
	if mark_scene == null or player == null:
		return

	var mark = mark_scene.instantiate()

	get_tree().current_scene.add_child(mark)

	mark.global_position = player.global_position

func perform_ground_wave_attack() -> void:
	if ground_wave_scene == null or player == null:
		return

	var wave = ground_wave_scene.instantiate()

	get_tree().current_scene.add_child(wave)

	var direction = sign(player.global_position.x - global_position.x)

	if direction == 0:
		direction = 1

	wave.direction = Vector2(direction, 0)
	wave.global_position = attack_origin.global_position
	wave.scale.x = direction
