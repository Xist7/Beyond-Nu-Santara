extends CharacterBody2D

enum BossState {
	Entering,
	Attacking,
	Teleporting,
	Dead
}

@export var player: CharacterBody2D
@export_group("References")
@export var beam_scene: PackedScene
@export var entry_point: Marker2D
@export var combat_point: Marker2D
@export var left_point: Marker2D
@export var right_point: Marker2D
@export var entry_duration: float = 2.0
@export_group("Beam Settings")
@export var charge_time: float = 1.0
@export var beam_gap: float = 0.35
@export var beam_cooldown: float = 1.5

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var charge_sphere: AnimatedSprite2D = $ChargeSphere

@onready var beam_origins: Array[Marker2D] = [
	$BeamOrigin,
	$BeamOrigin2,
	$BeamOrigin3
]

var current_state: BossState = BossState.Entering
var current_beam: Area2D = null
var attacking := false
var attack_interrupted := false
var is_teleporting := false
var teleport_index := 0

func _ready() -> void:
	current_state = BossState.Entering

	global_position = entry_point.global_position

	await enter_arena()

	current_state = BossState.Attacking
	start_attack_loop()

func enter_arena() -> void:
	var tween = create_tween()

	tween.tween_property(
		self,
		"global_position",
		combat_point.global_position,
		entry_duration
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	await tween.finished

func start_attack_loop() -> void:
	if attacking:
		return

	attacking = true

	while current_state != BossState.Dead:
		if current_state == BossState.Attacking:
			await start_beam_attack()

		await get_tree().create_timer(beam_cooldown).timeout

	attacking = false

func start_beam_attack() -> void:
	attack_interrupted = false

	for origin in beam_origins:
		if attack_interrupted:
			break

		if current_state != BossState.Attacking:
			break

		if not is_instance_valid(player):
			break

		var target_direction = origin.global_position.direction_to(
			player.global_position
		)

		charge_sphere.global_position = origin.global_position
		charge_sphere.show()
		charge_sphere.play("Charging")


		await get_tree().create_timer(charge_time).timeout

		if attack_interrupted:
			break

		charge_sphere.hide()


		var beam = beam_scene.instantiate() as Area2D
		get_tree().current_scene.add_child(beam)

		beam.global_position = origin.global_position
		beam.call("setup", self, target_direction)

		current_beam = beam

		beam.call("activate")

		var beam_duration = beam.get("duration")

		await get_tree().create_timer(
			beam_duration + beam_gap
		).timeout

		if attack_interrupted:
			break

		current_beam = null

	charge_sphere.hide()

func on_beam_hit(beam: Area2D) -> void:
	if attack_interrupted:
		return

	attack_interrupted = true

	charge_sphere.hide()

	if is_instance_valid(beam):
		beam.queue_free()

	current_beam = null
