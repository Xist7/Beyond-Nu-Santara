extends CharacterBody2D

# Boss stage 5: ALIF MAGOTO
# - intro: melayang di kanan (armor terbang) selama dialog
# - badan bisa dilewati player (digambar di belakang), jadi player bisa bolak-balik
# - fase 1 (HP > 50%): terbang di belakang, mengikuti player dari udara & menembak laser
# - fase 2 (HP < 50%): mendarat ke tanah, mengejar, lompat ke blok lain, tidak bisa jatuh ke void
#     didekati -> menginjak, player di atas kepala -> meninju ke atas,
#     sesekali terbang ke kiri / kanan arena dan menembak laser dari udara
# - laser: garis bidik mengikuti player, mengunci, lalu sinar besar ditembakkan

signal defeated

@export var beam_scene: PackedScene          # (lama, tidak dipakai lagi)
@export var player: CharacterBody2D
@export var Max_HP: int = 400   # golem 200, naga 300
@export_group("Movement")
@export var walk_speed: float = 85.0
@export var jump_velocity: float = -480.0
@export var fly_speed: float = 220.0
@export var chase_speed_mult: float = 1.8   # fase 2: lari mengejar player lebih cepat
@export_group("Attack")
@export var laser_damage: int = 15
@export var stomp_damage: int = 15
@export var punch_damage: int = 12
@export var touch_damage: int = 8              # damage kalau player menyenggol badan Alif
@export var touch_cooldown: float = 0.8
@export var laser_cooldown := Vector2(2.4, 3.4)   # acak antara x dan y detik

const HALF_HEIGHT = 43.0                         # capsule 86 px
const LASER_LENGTH = 900.0
const LASER_GLOW = Color(0.7, 0.15, 1.0, 0.35)
const LASER_MID = Color(1.0, 0.3, 0.95, 0.95)
const LASER_CORE = Color(1.0, 0.95, 1.0, 1.0)
const AIM_COLOR = Color(1.0, 0.3, 0.9, 0.55)
const LASER_SFX = preload("res://asset/music/shoot/678372__msx2plus__a-nice-big-zippy-zap.wav")
const HIT_SFX = preload("res://asset/sounds/hurt.wav")
const DIE_SFX = preload("res://asset/sounds/explosion.wav")

enum State { IDLE, INTRO, FIGHT, BUSY, DEAD }
var state := State.IDLE
var current_HP: int
var flying := false
var phase_two := false

var laser_timer := 2.0
var melee_timer := 0.0
var hover_timer := 4.0
var jump_timer := 0.0
var touch_timer := 0.0
var bob_t := 0.0
var base_sprite_y := 0.0
var last_safe_pos := Vector2.ZERO
var arena_left := -INF
var arena_right := INF
var arena_top := -INF
var arena_bottom := INF
var active_fx: Array[Node] = []

var thruster: CPUParticles2D

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var hp_bar: TextureProgressBar = $Boss3HP


func _ready() -> void:
	add_to_group("boss")
	current_HP = Max_HP
	hp_bar.max_value = Max_HP
	hp_bar.value = Max_HP
	base_sprite_y = sprite.position.y
	last_safe_pos = global_position
	# serangan lama berbasis timer dimatikan, semua diatur AI di bawah
	if has_node("BeamAttackTimer"):
		$BeamAttackTimer.stop()
	if has_node("BeamWarning"):
		$BeamWarning.visible = false
	_make_thruster()
	modulate.a = 0.0   # belum kelihatan sampai muncul di intro
	# player bisa menembus Alif (tidak terhalang saat bolak-balik), Alif di belakang player
	z_index = -1
	if player:
		add_collision_exception_with(player)
		player.add_collision_exception_with(self)


# ================================================================ intro

# dipanggil Story.gd saat masuk stage 5: muncul melayang di sisi kanan player
func begin_intro() -> void:
	_find_arena()
	state = State.INTRO
	flying = true
	velocity = Vector2.ZERO
	var p := player.global_position
	var x := clampf(p.x + 120.0, arena_left + 40.0, arena_right - 40.0)
	var target := Vector2(x, p.y - 60.0)
	global_position = target + Vector2(0, -120)
	sprite.flip_h = true   # menghadap player (kiri)
	modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 0.4)
	tw.parallel().tween_property(self, "global_position", target, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


# dialog selesai: terbang ke tengah, mendarat, lalu mulai bertarung
func start_fight() -> void:
	if state == State.DEAD:
		return
	if arena_left == -INF:
		_find_arena()
	state = State.BUSY
	flying = true
	var center_x := (arena_left + arena_right) / 2.0
	_face(center_x - global_position.x)
	var dur := absf(center_x - global_position.x) / fly_speed + 0.3
	var tw := create_tween()
	tw.tween_property(self, "global_position:x", center_x, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	# fase 1: tetap terbang di belakang
	laser_timer = 1.0
	if state != State.DEAD:
		state = State.FIGHT


const AIR_HEIGHT = 110.0     # tinggi melayang di atas player (fase 1)
const AIR_FOLLOW = 1.6       # seberapa cepat mengikuti posisi player di udara

# fase 1: melayang di belakang, mengikuti player dari atas, menembak laser
func _think_air(delta: float) -> void:
	if phase_two:
		_enter_phase_two()
		return
	if not is_instance_valid(player) or player.is_dead:
		return
	laser_timer -= delta
	# terbang ke titik acak (atas / bawah / kiri / kanan), ganti titik tiap beberapa detik
	air_timer -= delta
	if air_timer <= 0.0 or global_position.distance_to(air_target) < 8.0:
		air_target = _random_air_point()
		air_timer = randf_range(1.8, 3.2)
	global_position = global_position.lerp(air_target, clampf(AIR_FOLLOW * delta, 0.0, 1.0))
	_face(player.global_position.x - global_position.x)
	if laser_timer <= 0.0:
		_air_laser()


var air_target := Vector2.ZERO
var air_timer := 0.0

# titik acak di udara arena; tidak terlalu dekat lantai (fase 1 belum boleh mendarat)
func _random_air_point() -> Vector2:
	var low := arena_bottom - HALF_HEIGHT - 60.0
	var high := maxf(arena_top + 40.0, player.global_position.y - 220.0)
	var p := Vector2(randf_range(arena_left + 40.0, arena_right - 40.0), randf_range(high, low))
	# jangan pas di atas kepala player
	if absf(p.x - player.global_position.x) < 40.0:
		p.x += 80.0 if p.x < (arena_left + arena_right) / 2.0 else -80.0
	return p


func _air_laser() -> void:
	state = State.BUSY
	await _laser(0.9)
	laser_timer = randf_range(laser_cooldown.x, laser_cooldown.y)
	if state != State.DEAD:
		state = State.FIGHT


# HP di bawah 50%: armor dimatikan, Alif mendarat dan bertarung di tanah
func _enter_phase_two() -> void:
	state = State.BUSY
	_shake(3.0, 0.4)
	await _land()
	_shockwave(global_position + Vector2(0, HALF_HEIGHT))
	melee_timer = 0.8
	laser_timer = 1.5
	hover_timer = randf_range(5.0, 7.0)
	if state != State.DEAD:
		state = State.FIGHT


# matikan armor terbang dan jatuh ke lantai
func _land() -> void:
	flying = false
	velocity = Vector2.ZERO
	await get_tree().physics_frame
	while not is_on_floor() and state != State.DEAD:
		await get_tree().physics_frame
	_dust(global_position + Vector2(0, HALF_HEIGHT), 10)


# ================================================================ fisika & AI

func _physics_process(delta: float) -> void:
	if state == State.IDLE or state == State.DEAD:
		return
	bob_t += delta
	thruster.emitting = flying
	_check_touch(delta)

	if flying:
		# posisi diatur tween / _think_air, plus efek melayang naik-turun
		sprite.position.y = base_sprite_y + sin(bob_t * 3.0) * 3.0
		_play("Jump")
		if state == State.FIGHT and not phase_two:
			_think_air(delta)
		elif state == State.FIGHT:
			_enter_phase_two()
		return
	sprite.position.y = base_sprite_y

	velocity.y += get_gravity().y * delta
	if state == State.FIGHT:
		_think(delta)
	elif is_on_floor():
		velocity.x = move_toward(velocity.x, 0.0, 700.0 * delta)
	move_and_slide()

	if is_on_floor():
		last_safe_pos = global_position
	elif global_position.y > arena_bottom + 40.0:
		_recover()

	if state == State.FIGHT:
		if not is_on_floor():
			_play("Jump")
		elif absf(velocity.x) > 5.0:
			_play("Walk")
		else:
			_play("Idle")


func _think(delta: float) -> void:
	if not is_instance_valid(player) or player.is_dead:
		velocity.x = move_toward(velocity.x, 0.0, 700.0 * delta)
		return
	laser_timer -= delta
	melee_timer -= delta
	hover_timer -= delta
	jump_timer -= delta

	var to := player.global_position - global_position
	var dx := absf(to.x)
	var my_feet := global_position.y + HALF_HEIGHT
	var p_feet := player.global_position.y + 10.0
	var my_head := global_position.y - HALF_HEIGHT
	_face(to.x)

	# player di atas kepala -> tinju ke atas
	if melee_timer <= 0.0 and dx < 34.0 and p_feet < my_head + 14.0 and p_feet > my_head - 60.0:
		_punch()
		return
	# player sangat dekat di lantai yang sama -> tendang
	if melee_timer <= 0.0 and is_on_floor() and dx < 45.0 and absf(p_feet - my_feet) < 24.0:
		_kick()
		return
	# player agak dekat -> lompat & injak
	if melee_timer <= 0.0 and is_on_floor() and dx < 90.0 and absf(p_feet - my_feet) < 24.0:
		_stomp()
		return
	# fase 2: terbang ke sisi arena lalu tembak dari udara
	if phase_two and hover_timer <= 0.0 and is_on_floor():
		_hover_attack()
		return
	if laser_timer <= 0.0 and is_on_floor():
		_ground_laser()
		return

	# mengejar player
	var dir := signf(to.x)
	if phase_two and is_on_floor() and jump_timer <= 0.0 and p_feet < my_feet - 40.0:
		# player di blok yang lebih tinggi: lompat ke sana
		velocity.y = jump_velocity
		velocity.x = dir * walk_speed * 1.5
		jump_timer = 1.4
	elif is_on_floor():
		# fase 1 (di tanah): jaga jarak ~7 blok
		# fase 2: agresif, terus lari mendekati player sampai jarak pukul
		var keep := 30.0 if phase_two else 110.0
		var speed := walk_speed * (chase_speed_mult if phase_two else 1.0)
		if dx > keep and _floor_ahead(dir):
			velocity.x = move_toward(velocity.x, dir * speed, 900.0 * delta)
		else:
			velocity.x = move_toward(velocity.x, 0.0, 700.0 * delta)


# ada pijakan di depan (boleh turun ke blok yang lebih rendah, asal bukan void)
func _floor_ahead(dir: float) -> bool:
	var from := global_position + Vector2(dir * 26.0, 0)
	var query := PhysicsRayQueryParameters2D.create(from, from + Vector2(0, 220))
	query.exclude = [get_rid(), player.get_rid()]
	return not get_world_2d().direct_space_state.intersect_ray(query).is_empty()


# terlanjur jatuh: armor menyala dan terbang kembali ke pijakan terakhir
func _recover() -> void:
	if state == State.DEAD or flying:
		return
	var prev := state
	state = State.BUSY
	flying = true
	velocity = Vector2.ZERO
	var tw := create_tween()
	tw.tween_property(self, "global_position", last_safe_pos + Vector2(0, -20), 0.8).set_trans(Tween.TRANS_SINE)
	await tw.finished
	await _land()
	if state != State.DEAD:
		state = State.FIGHT if prev != State.INTRO else prev


# ================================================================ serangan

# badan Alif bisa ditembus, tapi menyenggolnya tetap kena damage
func _check_touch(delta: float) -> void:
	touch_timer -= delta
	if state == State.INTRO or (flying and not phase_two) or touch_timer > 0.0 or not is_instance_valid(player) or player.is_dead:
		return
	var d := player.global_position - global_position
	# capsule Alif (r 17, tinggi 86) + capsule player (r 5, tinggi 20)
	if absf(d.x) < 17.0 + 5.0 and absf(d.y) < HALF_HEIGHT + 10.0:
		touch_timer = touch_cooldown
		player.take_damage(touch_damage, global_position)


func _ground_laser() -> void:
	state = State.BUSY
	velocity.x = 0.0
	await _laser(0.9 if not phase_two else 0.7)
	laser_timer = randf_range(laser_cooldown.x, laser_cooldown.y) * (1.3 if phase_two else 1.0)
	if state != State.DEAD:
		state = State.FIGHT


func _hover_attack() -> void:
	state = State.BUSY
	flying = true
	velocity = Vector2.ZERO
	# terbang ke sisi kiri atau kanan arena, agak di atas player
	var side := -1.0 if randf() < 0.5 else 1.0
	var x := arena_left + 50.0 if side < 0 else arena_right - 50.0
	var y := clampf(player.global_position.y - 90.0, arena_top + 40.0, arena_bottom - 80.0)
	var target := Vector2(x, y)
	var tw := create_tween()
	tw.tween_property(self, "global_position", target, global_position.distance_to(target) / fly_speed + 0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	for i in 2:
		if state == State.DEAD:
			return
		await _laser(0.65)
		await get_tree().create_timer(0.25, false).timeout
	if state == State.DEAD:
		return
	await _land()
	hover_timer = randf_range(6.0, 8.0)
	laser_timer = 1.5
	if state != State.DEAD:
		state = State.FIGHT


# injak: jongkok sebentar, lompat ke arah player, hantam tanah
func _stomp() -> void:
	state = State.BUSY
	velocity.x = 0.0
	melee_timer = 1.6
	_play("Idle")
	var tw := create_tween()
	tw.tween_property(sprite, "scale:y", sprite.scale.y * 0.85, 0.2)
	tw.tween_property(sprite, "scale:y", sprite.scale.y, 0.08)
	await tw.finished
	if state == State.DEAD:
		return
	var target_x := player.global_position.x
	velocity.y = -330.0
	velocity.x = clampf((target_x - global_position.x) / 0.65, -260.0, 260.0)
	_play("Jump")
	await get_tree().physics_frame
	await get_tree().physics_frame
	while not is_on_floor() and state != State.DEAD:
		await get_tree().physics_frame
	if state == State.DEAD:
		return
	velocity.x = 0.0
	# hantaman: gelombang kejut + debu
	var feet := global_position + Vector2(0, HALF_HEIGHT)
	_shockwave(feet)
	_shake(3.0, 0.25)
	var p_feet := player.global_position + Vector2(0, 10)
	if absf(p_feet.x - feet.x) < 55.0 and absf(p_feet.y - feet.y) < 26.0:
		player.take_damage(stomp_damage, feet)
	await get_tree().create_timer(0.35, false).timeout
	if state != State.DEAD:
		state = State.FIGHT


@export var kick_damage: int = 12

# tendang: ancang-ancang, maju sedikit sambil menendang, player terpental ke samping
func _kick() -> void:
	state = State.BUSY
	velocity.x = 0.0
	melee_timer = 1.3
	var dir := -1.0 if sprite.flip_h else 1.0
	_play("Attack")
	var tw := create_tween()
	tw.tween_property(sprite, "rotation", -0.25 * dir, 0.18)   # condong ke belakang
	await tw.finished
	if state == State.DEAD:
		return
	velocity.x = dir * 260.0   # menerjang
	var tw2 := create_tween()
	tw2.tween_property(sprite, "rotation", 0.3 * dir, 0.08)
	await get_tree().create_timer(0.12, false).timeout
	var foot := global_position + Vector2(dir * 30.0, 20.0)
	_punch_fx(foot + Vector2(0, 8))
	if is_instance_valid(player) and not player.is_dead:
		var d := player.global_position - foot
		if absf(d.x) < 34.0 and absf(d.y) < 34.0:
			player.take_damage(kick_damage, global_position)
			player.velocity = Vector2(dir * 420.0, -220.0)
	velocity.x = 0.0
	create_tween().tween_property(sprite, "rotation", 0.0, 0.15)
	await get_tree().create_timer(0.35, false).timeout
	if state != State.DEAD:
		state = State.FIGHT


# tinju ke atas: player yang berdiri di kepala dipukul jauh
func _punch() -> void:
	state = State.BUSY
	velocity.x = 0.0
	melee_timer = 1.2
	_play("Attack")
	await get_tree().create_timer(0.15, false).timeout
	if state == State.DEAD:
		return
	var head := global_position + Vector2(0, -HALF_HEIGHT)
	_punch_fx(head)
	var to := player.global_position - global_position
	if absf(to.x) < 44.0 and player.global_position.y < head.y + 16.0 and player.global_position.y > head.y - 80.0:
		# arah terpental: menjauh dari Alif (kalau pas di tengah, ke arah tengah arena)
		var away := signf(to.x)
		if away == 0.0:
			away = signf((arena_left + arena_right) / 2.0 - global_position.x)
		player.take_damage(punch_damage, player.global_position - Vector2(away * 20.0, -10.0))
		player.velocity = Vector2(away * 380.0, -360.0)
	await get_tree().create_timer(0.35, false).timeout
	if state != State.DEAD:
		state = State.FIGHT


# ================================================================ laser

# 1. garis bidik mengikuti player  2. garis mengunci & berkedip  3. sinar besar ditembakkan
func _laser(track_time: float) -> void:
	var fx := Node2D.new()
	fx.z_index = 5
	get_parent().add_child(fx)
	active_fx.append(fx)

	var aim := Line2D.new()
	aim.width = 1.5
	aim.default_color = AIM_COLOR
	fx.add_child(aim)

	# bola energi di tangan
	var orb := Polygon2D.new()
	orb.polygon = _circle(1.0, 12)
	orb.color = LASER_MID
	fx.add_child(orb)
	var orb_core := Polygon2D.new()
	orb_core.polygon = _circle(0.55, 12)
	orb_core.color = LASER_CORE
	orb.add_child(orb_core)

	var angle := (player.global_position - _laser_origin()).angle()
	var t := 0.0
	var total := track_time + 0.3
	while t < total:
		if state == State.DEAD or not is_instance_valid(fx):
			_free_fx(fx)
			return
		var delta := get_physics_process_delta_time()
		t += delta
		var origin := _laser_origin()
		var locked := t > track_time
		if not locked and is_instance_valid(player):
			# mengikuti player
			angle = lerp_angle(angle, (player.global_position - origin).angle(), 8.0 * delta)
			_face(player.global_position.x - global_position.x)
		var end := _laser_end(origin, angle)
		aim.points = PackedVector2Array([origin, end])
		if locked:
			aim.width = 3.0
			aim.default_color = Color(1, 1, 1, 0.9) if int(t * 30.0) % 2 == 0 else AIM_COLOR
		else:
			aim.default_color = Color(AIM_COLOR, 0.35 + 0.25 * sin(t * 25.0))
		orb.position = origin
		orb.scale = Vector2.ONE * (1.5 + 3.0 * clampf(t / total, 0.0, 1.0) + 0.5 * sin(t * 40.0))
		await get_tree().physics_frame

	aim.queue_free()
	_play("Attack")
	if get_tree().current_scene.has_method("play_sfx"):
		get_tree().current_scene.play_sfx(LASER_SFX, 0.7, -2.0)
	_shake(2.0, 0.35)

	# sinar: lapisan glow, tengah, inti putih
	var glow := _beam_line(26.0, LASER_GLOW)
	var mid := _beam_line(13.0, LASER_MID)
	var core := _beam_line(5.0, LASER_CORE)
	fx.add_child(glow)
	fx.add_child(mid)
	fx.add_child(core)
	var sparks := _sparks()
	fx.add_child(sparks)

	var fire_time := 0.5
	var hit := false
	t = 0.0
	while t < fire_time:
		if state == State.DEAD or not is_instance_valid(fx):
			_free_fx(fx)
			return
		var delta := get_physics_process_delta_time()
		t += delta
		var origin := _laser_origin()
		var end := _laser_end(origin, angle)
		# melebar cepat, bergetar, lalu menipis
		var k := clampf(t / 0.06, 0.0, 1.0) * clampf((fire_time - t) / 0.15, 0.0, 1.0)
		var jitter := 1.0 + 0.15 * sin(t * 90.0)
		for pair in [[glow, 26.0], [mid, 13.0], [core, 5.0]]:
			var line: Line2D = pair[0]
			line.points = PackedVector2Array([origin, end])
			line.width = pair[1] * k * jitter
		orb.position = origin
		orb.scale = Vector2.ONE * 5.0 * k
		sparks.global_position = end
		sparks.emitting = true
		if not hit and k > 0.5 and is_instance_valid(player) and not player.is_dead:
			var closest := Geometry2D.get_closest_point_to_segment(player.global_position, origin, end)
			if closest.distance_to(player.global_position) < 12.0:
				hit = true
				player.take_damage(laser_damage, closest)
		await get_tree().physics_frame
	_free_fx(fx)


# laser keluar dari mata (visor ungu): di sprite asli sekitar px (143, 64) dari frame 256x256
const EYE_OFFSET = Vector2(6.0, -29.0)

func _laser_origin() -> Vector2:
	var dir := -1.0 if sprite.flip_h else 1.0
	return global_position + Vector2(sprite.position.x + dir * EYE_OFFSET.x, sprite.position.y + EYE_OFFSET.y)


# sinar menembus tembok & platform (tidak terhalang tile)
func _laser_end(origin: Vector2, angle: float) -> Vector2:
	return origin + Vector2.from_angle(angle) * LASER_LENGTH


func _beam_line(w: float, color: Color) -> Line2D:
	var l := Line2D.new()
	l.width = w
	l.default_color = color
	l.begin_cap_mode = Line2D.LINE_CAP_ROUND
	l.end_cap_mode = Line2D.LINE_CAP_ROUND
	return l


func _sparks() -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.amount = 24
	p.lifetime = 0.3
	p.explosiveness = 0.2
	p.direction = Vector2.UP
	p.spread = 180.0
	p.gravity = Vector2(0, 300)
	p.initial_velocity_min = 60.0
	p.initial_velocity_max = 140.0
	p.scale_amount_min = 1.5
	p.scale_amount_max = 3.0
	p.color = LASER_MID
	p.emitting = false
	return p


func _free_fx(fx: Node) -> void:
	active_fx.erase(fx)
	if is_instance_valid(fx):
		fx.queue_free()


# ================================================================ efek

func _make_thruster() -> void:
	thruster = CPUParticles2D.new()
	thruster.position = Vector2(0, HALF_HEIGHT - 4)
	thruster.amount = 30
	thruster.lifetime = 0.35
	thruster.direction = Vector2.DOWN
	thruster.spread = 18.0
	thruster.gravity = Vector2.ZERO
	thruster.initial_velocity_min = 70.0
	thruster.initial_velocity_max = 120.0
	thruster.scale_amount_min = 2.0
	thruster.scale_amount_max = 4.0
	var grad := Gradient.new()
	grad.set_color(0, Color(0.8, 0.95, 1.0, 1.0))
	grad.set_color(1, Color(0.6, 0.2, 1.0, 0.0))
	thruster.color_ramp = grad
	thruster.emitting = false
	add_child(thruster)


func _shockwave(pos: Vector2) -> void:
	var ring := Line2D.new()
	ring.points = _circle(1.0, 24)
	ring.closed = true
	ring.width = 0.15
	ring.default_color = Color(1.0, 0.5, 0.95, 0.9)
	ring.global_position = pos
	ring.scale = Vector2(8, 3)
	get_parent().add_child(ring)
	var tw := ring.create_tween()
	tw.tween_property(ring, "scale", Vector2(60, 14), 0.3).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(ring, "modulate:a", 0.0, 0.3)
	tw.tween_callback(ring.queue_free)
	_dust(pos, 16)


func _dust(pos: Vector2, amount: int) -> void:
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.amount = amount
	p.lifetime = 0.45
	p.explosiveness = 1.0
	p.direction = Vector2.UP
	p.spread = 80.0
	p.gravity = Vector2(0, 200)
	p.initial_velocity_min = 40.0
	p.initial_velocity_max = 110.0
	p.scale_amount_min = 2.0
	p.scale_amount_max = 4.0
	p.color = Color(0.85, 0.85, 0.95, 0.8)
	p.global_position = pos
	get_parent().add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)


func _punch_fx(pos: Vector2) -> void:
	var star := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in 16:
		var r := 1.0 if i % 2 == 0 else 0.45
		pts.append(Vector2.from_angle(TAU * i / 16.0) * r)
	star.polygon = pts
	star.color = Color(1, 0.9, 0.5, 0.95)
	star.global_position = pos + Vector2(0, -8)
	star.scale = Vector2.ONE * 4.0
	get_parent().add_child(star)
	var tw := star.create_tween()
	tw.tween_property(star, "scale", Vector2.ONE * 18.0, 0.18).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(star, "modulate:a", 0.0, 0.2)
	tw.tween_callback(star.queue_free)
	_shake(2.5, 0.2)


func _shake(strength: float, duration: float) -> void:
	if is_instance_valid(player) and player.has_method("_shake_camera"):
		player._shake_camera(strength, duration)


func _circle(r: float, n: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		pts.append(Vector2.from_angle(TAU * i / n) * r)
	return pts


# ================================================================ HP

func take_damage(amount: int, _damage_source_position: Vector2 = Vector2.ZERO) -> void:
	if state == State.DEAD or state == State.INTRO or state == State.IDLE:
		return
	current_HP = max(0, current_HP - amount)
	hp_bar.value = current_HP
	sprite.modulate = Color(1, 0.4, 0.4)
	create_tween().tween_property(sprite, "modulate", Color.WHITE, 0.15)
	if current_HP <= 0:
		die()
		return
	if not phase_two and current_HP <= Max_HP * 0.5:
		phase_two = true   # fase 1 di udara -> _think_air akan mendaratkan Alif


func die() -> void:
	if state == State.DEAD:
		return
	state = State.DEAD
	flying = false
	thruster.emitting = false
	for fx in active_fx.duplicate():
		_free_fx(fx)
	hp_bar.visible = false
	$CollisionShape2D.set_deferred("disabled", true)
	if get_tree().current_scene.has_method("play_sfx"):
		get_tree().current_scene.play_sfx(DIE_SFX)

	var base := sprite.position
	var tw := create_tween()
	for i in 10:
		var shake := Vector2(randf_range(-4, 4), randf_range(-3, 3))
		tw.tween_property(sprite, "position", base + shake, 0.06)
		tw.parallel().tween_property(sprite, "modulate", Color(3, 3, 3) if i % 2 == 0 else Color(1, 0.3, 0.9), 0.06)
	tw.tween_property(sprite, "position", base, 0.05)
	tw.tween_property(sprite, "modulate:a", 0.0, 0.8)
	await tw.finished
	defeated.emit()
	queue_free()


# ================================================================ util

func _find_arena() -> void:
	var tiles: TileMapLayer = get_parent().get_node_or_null("TileLayer")
	if tiles == null:
		return
	var r := tiles.get_used_rect()
	var half := Vector2(tiles.tile_set.tile_size) / 2.0
	var tl := tiles.to_global(tiles.map_to_local(r.position) - half)
	var br := tiles.to_global(tiles.map_to_local(r.end - Vector2i.ONE) + half)
	arena_left = tl.x
	arena_top = tl.y
	arena_right = br.x
	arena_bottom = br.y


func _face(dx: float) -> void:
	if dx != 0.0:
		sprite.flip_h = dx < 0.0


func _play(anim: String) -> void:
	if sprite.animation != anim:
		sprite.play(anim)
