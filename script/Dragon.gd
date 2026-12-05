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
@export var telegraph_length: float = 1200.0   # samakan dengan beam_length di DragonBeam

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

# tanda peringatan ditampilkan di layar (HUD), bukan di dunia game
var warning_layer: CanvasLayer
var active_warning: Node2D = null
var warning_target: Vector2

func _ready() -> void:
	warning_layer = CanvasLayer.new()
	add_child(warning_layer)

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

		# peringatan: tanda ⚠ + jalur tembakan berkedip
		var telegraph = _show_telegraph(origin.global_position, target_direction)

		await get_tree().create_timer(charge_time).timeout

		_clear_telegraph(telegraph)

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

func _show_telegraph(origin_pos: Vector2, direction: Vector2) -> Array:
	# garis jalur tembakan
	var line := Line2D.new()
	line.top_level = true   # pakai koordinat global, tapi ikut terhapus bersama naga
	line.width = 3.0
	line.default_color = Color(1, 0.2, 0.2, 0.8)
	line.add_point(origin_pos)
	line.add_point(origin_pos + direction * telegraph_length)
	add_child(line)

	# tanda peringatan di layar, menunjuk posisi naga
	var warning := _make_warning_sign()
	warning.scale = Vector2(2.5, 2.5)
	warning_layer.add_child(warning)
	active_warning = warning
	warning_target = origin_pos
	_update_warning_position()

	# keduanya berkedip selama charge
	for node in [line, warning]:
		var blink = node.create_tween().set_loops()
		blink.tween_property(node, "modulate:a", 0.15, 0.1)
		blink.tween_property(node, "modulate:a", 1.0, 0.1)

	return [line, warning]


func _process(_delta: float) -> void:
	# kamera ikut player, jadi posisi tanda di layar perlu diperbarui terus
	if is_instance_valid(active_warning):
		_update_warning_position()


# taruh tanda di posisi naga di layar; kalau naga di luar layar, tempel di pinggir layar
func _update_warning_position() -> void:
	var screen_size = get_viewport().get_visible_rect().size
	var screen_pos = get_viewport().get_canvas_transform() * warning_target
	screen_pos.y -= 60   # sedikit di atas mulut naga
	var margin = 40.0
	screen_pos.x = clamp(screen_pos.x, margin, screen_size.x - margin)
	screen_pos.y = clamp(screen_pos.y, margin, screen_size.y - margin)
	active_warning.position = screen_pos


func _clear_telegraph(telegraph: Array) -> void:
	for node in telegraph:
		if is_instance_valid(node):
			node.queue_free()


# segitiga kuning dengan tanda seru
func _make_warning_sign() -> Node2D:
	var warning_sign := Node2D.new()

	var outline := Polygon2D.new()
	outline.polygon = PackedVector2Array([Vector2(0, -14), Vector2(13, 9), Vector2(-13, 9)])
	outline.color = Color(0.25, 0.1, 0.0)
	warning_sign.add_child(outline)

	var triangle := Polygon2D.new()
	triangle.polygon = PackedVector2Array([Vector2(0, -11), Vector2(10, 7), Vector2(-10, 7)])
	triangle.color = Color(1, 0.85, 0.1)
	warning_sign.add_child(triangle)

	var bar := Polygon2D.new()
	bar.polygon = PackedVector2Array([Vector2(-1.5, -6), Vector2(1.5, -6), Vector2(1.5, 1), Vector2(-1.5, 1)])
	bar.color = Color.BLACK
	warning_sign.add_child(bar)

	var dot := Polygon2D.new()
	dot.polygon = PackedVector2Array([Vector2(-1.5, 3), Vector2(1.5, 3), Vector2(1.5, 5.5), Vector2(-1.5, 5.5)])
	dot.color = Color.BLACK
	warning_sign.add_child(dot)

	return warning_sign


func on_beam_hit(beam: Area2D) -> void:
	if attack_interrupted:
		return

	attack_interrupted = true

	charge_sphere.hide()

	if is_instance_valid(beam):
		beam.queue_free()

	current_beam = null
