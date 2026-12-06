extends CharacterBody2D

enum BossState {
	Entering,
	Attacking,
	Teleporting,
	Dead
}

@export var player: CharacterBody2D
@export var Max_HP: int = 350   # lebih tebal dari Boss 1 (200)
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
@export_group("Spray Settings")
@export var spray_chance: float = 0.4        # peluang pakai semburan, bukan laser
@export var spray_waves: int = 1             # berapa kali menyembur
@export var spray_count: int = 7             # jumlah bola api per semburan
@export var spray_angle: float = 50.0        # lebar kipas semburan (derajat)
@export var spray_wave_gap: float = 0.35
@export var spray_charge: float = 0.7
@export var spray_damage: int = 8
@export var spray_speed: float = 220.0

const FIREBALL_SCRIPT = preload("res://script/DragonFireball.gd")
# suara serangan
const LASER_CHARGE_SFX = preload("res://asset/music/shoot/219622__ani_music__little-zap-zaps_1a.wav")
const LASER_FIRE_SFX = preload("res://asset/music/shoot/435496__etcd_09__zap-clap.wav")
const SPRAY_SFX = preload("res://asset/sounds/power_up.wav")
const VANISH_SFX = preload("res://asset/music/menu/Back Touch menu.wav")
const APPEAR_SFX = preload("res://asset/music/menu/Touch Menu.wav")
const DIE_SFX = preload("res://asset/sounds/explosion.wav")
const SPRAY_ALERT_COLOR = Color(0.3, 0.75, 1.0, 0.8)   # biru, sama dengan bola energi

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var charge_sphere: AnimatedSprite2D = $ChargeSphere
@onready var hp_bar: TextureProgressBar = $Boss2HP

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

var current_HP: int
var origin_base_x: Array[float] = []   # posisi asli mulut naga saat menghadap kanan

func _ready() -> void:
	warning_layer = CanvasLayer.new()
	add_child(warning_layer)

	current_HP = Max_HP
	hp_bar.max_value = Max_HP
	hp_bar.value = current_HP

	for origin in beam_origins:
		origin_base_x.append(origin.position.x)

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
		if current_state == BossState.Attacking and _player_alive():
			# pilih serangan: laser atau semburan bola api
			if randf() < spray_chance:
				await start_spray_attack()
			else:
				await start_beam_attack()

		# fase 2: setelah tiap rangkaian tembakan, pindah ke sisi lain arena
		if current_state != BossState.Dead and is_phase_two() and _player_alive():
			await teleport_to_next_side()

		await get_tree().create_timer(beam_cooldown).timeout

	attacking = false

func start_beam_attack() -> void:
	attack_interrupted = false

	for origin in beam_origins:
		if attack_interrupted:
			break

		if current_state != BossState.Attacking:
			break

		if not _player_alive():
			break

		_face_player()

		var target_direction = origin.global_position.direction_to(
			player.global_position
		)

		charge_sphere.global_position = origin.global_position
		charge_sphere.show()
		charge_sphere.play("Charging")
		_sfx(LASER_CHARGE_SFX)

		# laser = serangan biasa: cukup garis jalur tembakan, tanpa tanda ⚠
		var telegraph = _show_telegraph(origin.global_position, target_direction, Color(1, 0.2, 0.2, 0.8), false)

		await get_tree().create_timer(charge_time).timeout

		_clear_telegraph(telegraph)

		# berhenti kalau diserang balik atau player mati saat charge
		if attack_interrupted or not _player_alive():
			break

		charge_sphere.hide()


		var beam = beam_scene.instantiate() as Area2D
		get_tree().current_scene.add_child(beam)

		beam.global_position = origin.global_position
		beam.call("setup", self, target_direction)

		current_beam = beam

		beam.call("activate")
		_sfx(LASER_FIRE_SFX, 0.8)

		var beam_duration = beam.get("duration")

		await get_tree().create_timer(
			beam_duration + beam_gap
		).timeout

		if attack_interrupted:
			break

		current_beam = null

	charge_sphere.hide()

# semburan bola api berbentuk kipas, diarahkan ke posisi player tiap gelombang
func start_spray_attack() -> void:
	attack_interrupted = false
	_face_player()
	var origin: Marker2D = beam_origins[0]

	# peringatan: bola charge + tanda ⚠ + garis kipas berkedip
	charge_sphere.global_position = origin.global_position
	charge_sphere.show()
	charge_sphere.play("Charging")
	var aim = origin.global_position.direction_to(player.global_position)
	var edge = _show_telegraph(origin.global_position, aim.rotated(deg_to_rad(spray_angle / 2)), SPRAY_ALERT_COLOR, false)   # cukup 1 tanda ⚠, garisnya 2
	var telegraph = _show_telegraph(origin.global_position, aim.rotated(deg_to_rad(-spray_angle / 2)), SPRAY_ALERT_COLOR)

	await get_tree().create_timer(spray_charge).timeout
	_clear_telegraph(telegraph)
	_clear_telegraph(edge)
	charge_sphere.hide()

	for wave in spray_waves:
		if attack_interrupted or current_state != BossState.Attacking or not _player_alive():
			break
		_face_player()
		var dir = origin.global_position.direction_to(player.global_position)
		_fire_spray(origin.global_position, dir)
		await get_tree().create_timer(spray_wave_gap).timeout


func _fire_spray(from: Vector2, center_dir: Vector2) -> void:
	_sfx(SPRAY_SFX, 1.3)
	for i in spray_count:
		# sebar rata dari sisi kiri ke kanan kipas
		var t = 0.0 if spray_count == 1 else float(i) / (spray_count - 1) - 0.5
		var fb := Area2D.new()
		fb.set_script(FIREBALL_SCRIPT)
		fb.direction = center_dir.rotated(deg_to_rad(spray_angle * t))
		fb.speed = spray_speed
		fb.damage = spray_damage
		fb.shooter = self
		fb.add_to_group("boss_projectile")
		get_tree().current_scene.add_child(fb)
		fb.global_position = from


# boleh menyerang hanya kalau player hidup DAN level naga sedang aktif
# (timer tetap jalan walau level dinonaktifkan, jadi perlu dicek manual)
func _player_alive() -> bool:
	return is_instance_valid(player) and not player.is_dead and can_process()


func is_phase_two() -> bool:
	return current_HP <= Max_HP * 0.5 and left_point != null and right_point != null


# menghilang, pindah ke sisi kiri/kanan bergantian, lalu muncul lagi
func teleport_to_next_side() -> void:
	current_state = BossState.Teleporting
	is_teleporting = true

	var targets = [right_point, left_point]
	var target: Marker2D = targets[teleport_index % 2]
	teleport_index += 1

	var tw = create_tween()
	_sfx(VANISH_SFX, 0.7)
	tw.tween_property(self, "modulate:a", 0.0, 0.3)
	await tw.finished

	global_position = target.global_position
	_face_player()

	tw = create_tween()
	_sfx(APPEAR_SFX, 0.7)
	tw.tween_property(self, "modulate:a", 1.0, 0.3)
	await tw.finished

	is_teleporting = false
	if current_state != BossState.Dead:
		current_state = BossState.Attacking


# hadap ke player; posisi mulut naga ikut dicerminkan
func _face_player() -> void:
	if not is_instance_valid(player):
		return
	var center_x = sprite.position.x
	var face_left = player.global_position.x < global_position.x + center_x
	sprite.flip_h = face_left
	for i in beam_origins.size():
		var base_x = origin_base_x[i]
		beam_origins[i].position.x = (2 * center_x - base_x) if face_left else base_x


func take_damage(amount: int, _damage_source_position: Vector2 = Vector2.ZERO) -> void:
	if current_state == BossState.Dead:
		return
	current_HP = max(0, current_HP - amount)
	hp_bar.value = current_HP

	# kedip merah saat kena
	sprite.modulate = Color(1, 0.4, 0.4)
	create_tween().tween_property(sprite, "modulate", Color.WHITE, 0.15)

	if current_HP <= 0:
		die()


# animasi mati: kedip putih-merah sambil bergetar, lalu jatuh dan memudar
func die() -> void:
	current_state = BossState.Dead
	var game_node = get_tree().current_scene
	if game_node.has_method("play_sfx"):
		game_node.play_sfx(DIE_SFX)
	attack_interrupted = true
	charge_sphere.hide()
	hp_bar.visible = false
	if is_instance_valid(current_beam):
		current_beam.queue_free()
	if is_instance_valid(active_warning):
		active_warning.queue_free()
	$CollisionShape2D.set_deferred("disabled", true)

	var base_pos = sprite.position
	var tw = create_tween()
	for i in 8:
		var shake = Vector2(randf_range(-4, 4), randf_range(-3, 3))
		tw.tween_property(sprite, "position", base_pos + shake, 0.06)
		tw.parallel().tween_property(sprite, "modulate", Color(3, 3, 3) if i % 2 == 0 else Color(1, 0.3, 0.3), 0.06)
	tw.tween_property(sprite, "position", base_pos, 0.05)
	tw.parallel().tween_property(sprite, "modulate", Color(1, 0.4, 0.4), 0.05)
	# jatuh sambil miring dan memudar
	tw.tween_property(sprite, "position:y", base_pos.y + 80, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(sprite, "rotation", deg_to_rad(25 if sprite.flip_h else -25), 0.9)
	tw.parallel().tween_property(sprite, "modulate:a", 0.0, 0.9)
	await tw.finished

	var game = get_tree().current_scene
	if is_instance_valid(player) and game.has_method("show_upgrade_choices"):
		game.call_deferred("show_upgrade_choices", player)
	queue_free()


func _show_telegraph(origin_pos: Vector2, direction: Vector2, color: Color = Color(1, 0.2, 0.2, 0.8), with_sign: bool = true) -> Array:
	# garis jalur tembakan
	var line := Line2D.new()
	line.top_level = true   # pakai koordinat global, tapi ikut terhapus bersama naga
	line.width = 3.0
	line.default_color = color
	line.add_point(origin_pos)
	line.add_point(origin_pos + direction * telegraph_length)
	add_child(line)

	if not with_sign:
		var line_blink = line.create_tween().set_loops()
		line_blink.tween_property(line, "modulate:a", 0.15, 0.1)
		line_blink.tween_property(line, "modulate:a", 1.0, 0.1)
		return [line]

	# tanda peringatan di layar, menunjuk posisi naga
	var warning := _make_warning_sign()
	warning.scale = Vector2(2.5, 2.5)
	warning_layer.add_child(warning)
	active_warning = warning
	_update_warning_position()

	# keduanya berkedip selama charge
	for node in [line, warning]:
		var blink = node.create_tween().set_loops()
		blink.tween_property(node, "modulate:a", 0.15, 0.1)
		blink.tween_property(node, "modulate:a", 1.0, 0.1)

	return [line, warning]


# level naga disembunyikan (pindah level): tanda peringatan di layar ikut hilang
func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and warning_layer:
		warning_layer.visible = is_visible_in_tree()


func _process(_delta: float) -> void:
	# kamera ikut player, jadi posisi tanda di layar perlu diperbarui terus
	if is_instance_valid(active_warning):
		# player mati: tanda langsung hilang
		if not _player_alive():
			active_warning.queue_free()
			return
		_update_warning_position()


const WARNING_OFFSET = Vector2(57, -52)

# taruh tanda di atas naga di layar; kalau naga di luar layar, tempel di pinggir layar
func _update_warning_position() -> void:
	var screen_size = get_viewport().get_visible_rect().size
	# di atas kepala naga (di atas tulisan NAGA), ikut kalau naga teleport
	var screen_pos = get_viewport().get_canvas_transform() * to_global(WARNING_OFFSET)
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


# putar suara serangan lewat Game.play_sfx (nada & volume bisa diatur)
func _sfx(stream: AudioStream, pitch: float = 1.0, volume_db: float = 0.0) -> void:
	var game = get_tree().current_scene
	if game and game.has_method("play_sfx"):
		game.play_sfx(stream, pitch, volume_db)
