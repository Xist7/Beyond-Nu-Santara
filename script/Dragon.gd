extends CharacterBody2D

enum BossState {
	Entering,
	Attacking,
	Teleporting,
	Dead
}

@export var player: CharacterBody2D
@export var Max_HP: int = 300   # golem 200, alif 400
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
@export var telegraph_length: float = 1200.0
@export var telegraph_walk: float = 0.8   # bagian dari waktu charge untuk garis "berjalan" dari naga ke ujung   # samakan dengan beam_length di DragonBeam
@export_group("Spray Settings")
@export var intro_lasers: int = 3            # serangan pertama selalu laser sebanyak ini
@export var spray_chance: float = 0.4        # setelah itu: peluang semburan (sisanya laser)
@export var spray_waves: int = 1             # berapa kali menyembur
@export var spray_count: int = 7             # jumlah bola api per semburan
@export var spray_angle: float = 50.0        # lebar kipas semburan (derajat)
@export var spray_wave_gap: float = 0.35
@export var spray_charge: float = 0.7
@export var spray_damage: int = 8
@export var touch_damage: int = 10           # player kena damage kalau menyentuh naga
@export var touch_cooldown: float = 0.8
@export_group("Fly Settings")
@export var fly_duration: float = 1.8        # lama terbang pindah sisi (fase 2)
@export var fly_height: float = 70.0         # setinggi apa lengkungan terbangnya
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
var attack_count := 0

# tanda peringatan ditampilkan di layar (HUD), bukan di dunia game
var warning_layer: CanvasLayer
var active_warning: Node2D = null
var warning_target: Vector2

var current_HP: int
var origin_base_x: Array[float] = []   # posisi asli mulut naga saat menghadap kanan

func _ready() -> void:
	warning_layer = CanvasLayer.new()
	add_child(warning_layer)
	_make_touch_area()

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
			# awal pertarungan: laser dulu beberapa kali, baru ada peluang semburan
			if attack_count >= intro_lasers and randf() < spray_chance:
				await start_spray_attack()
			else:
				await start_beam_attack()
			attack_count += 1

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

	# peringatan: bola charge + tanda ⚠ + 1 garis biru ke posisi player saat ini.
	# arah dikunci di sini, semburan nanti keluar ke arah garis ini (seperti laser)
	charge_sphere.global_position = origin.global_position
	charge_sphere.show()
	charge_sphere.play("Charging")
	var aim = origin.global_position.direction_to(player.global_position)
	var telegraph = _show_telegraph(origin.global_position, aim, SPRAY_ALERT_COLOR, true, spray_charge)

	await get_tree().create_timer(spray_charge).timeout
	_clear_telegraph(telegraph)
	charge_sphere.hide()

	for wave in spray_waves:
		if attack_interrupted or current_state != BossState.Attacking or not _player_alive():
			break
		_fire_spray(origin.global_position, aim)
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


# area sentuh: bentuknya sama dengan badan naga, sedikit lebih besar
var touch_area: Area2D
var touch_ready := true

func _make_touch_area() -> void:
	touch_area = Area2D.new()
	var body_shape: CollisionShape2D = $CollisionShape2D
	var shape := CollisionShape2D.new()
	shape.shape = body_shape.shape
	shape.position = body_shape.position
	shape.rotation = body_shape.rotation
	shape.scale = body_shape.scale * 1.1
	touch_area.add_child(shape)
	touch_area.collision_mask = 0xFFFFFFFF
	add_child(touch_area)


func _physics_process(_delta: float) -> void:
	if not touch_ready or is_teleporting or current_state == BossState.Dead or not _player_alive():
		return
	if touch_area.overlaps_body(player):
		touch_ready = false
		player.take_damage(touch_damage, global_position + $CollisionShape2D.position)
		await get_tree().create_timer(touch_cooldown).timeout
		touch_ready = true


# fase 2: terbang melengkung ke sisi lain arena, lewat di belakang blok
# (digambar di belakang tile & tidak bisa disentuh, jadi tidak menabrak player)
func teleport_to_next_side() -> void:
	current_state = BossState.Teleporting
	is_teleporting = true

	var targets = [right_point, left_point]
	var target: Marker2D = targets[teleport_index % 2]
	teleport_index += 1

	var start := global_position
	var end := target.global_position
	var peak := (start + end) / 2 + Vector2(0, -fly_height)

	# hadap ke arah terbang
	sprite.flip_h = end.x < start.x

	# masuk ke belakang blok: digambar di belakang tile, agak gelap, tanpa tabrakan
	var normal_z := z_index
	z_index = -1
	$CollisionShape2D.set_deferred("disabled", true)
	_sfx(VANISH_SFX, 0.7)

	var tw = create_tween()
	tw.tween_property(self, "modulate", Color(0.55, 0.55, 0.7), 0.25)
	tw.parallel().tween_method(func(t: float):
		# lengkungan bezier: start -> peak -> end
		var a := start.lerp(peak, t)
		var b := peak.lerp(end, t)
		global_position = a.lerp(b, t), 0.0, 1.0, fly_duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(self, "modulate", Color.WHITE, 0.25)
	await tw.finished

	z_index = normal_z
	$CollisionShape2D.set_deferred("disabled", false)
	_face_player()
	_sfx(APPEAR_SFX, 0.7)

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


func _show_telegraph(origin_pos: Vector2, direction: Vector2, color: Color = Color(1, 0.2, 0.2, 0.8), with_sign: bool = true, walk_time: float = -1.0) -> Array:
	if walk_time < 0:
		walk_time = charge_time
	# garis jalur tembakan
	var line := Line2D.new()
	line.top_level = true   # pakai koordinat global, tapi ikut terhapus bersama naga
	# garis meruncing: tebal di asal tembakan (naga), tipis di ujung -> arah jelas
	line.width = 16.0
	var taper := Curve.new()
	taper.add_point(Vector2(0.0, 1.0))
	taper.add_point(Vector2(1.0, 0.12))
	line.width_curve = taper
	line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	line.default_color = color
	line.add_point(origin_pos)
	line.add_point(origin_pos)
	add_child(line)
	var end_pos := origin_pos + direction * telegraph_length

	# garis memanjang dari mulut naga ke arah tembakan
	var grow := line.create_tween()
	grow.tween_method(func(p: Vector2): line.set_point_position(1, p), origin_pos, end_pos, walk_time * telegraph_walk) 		

	# kilatan terang yang terus berjalan menjauh dari naga: jelas datang dari kiri atau kanan
	for k in 3:
		var streak := Line2D.new()
		streak.width = 7.0
		streak.default_color = Color(color.r * 1.5, color.g * 1.5, color.b * 1.5, 1.0)
		streak.add_point(Vector2.ZERO)
		streak.add_point(-direction * 60.0)   # ekor di belakang, kepala ke depan
		streak.position = origin_pos
		streak.modulate.a = 0.0
		line.add_child(streak)
		var run := streak.create_tween().set_loops()
		run.tween_interval(k * 0.15)
		run.tween_property(streak, "modulate:a", 1.0, 0.0)
		run.tween_property(streak, "position", end_pos, 0.45).from(origin_pos)
		run.tween_property(streak, "modulate:a", 0.0, 0.0)
		run.tween_interval(0.45 - k * 0.15)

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
