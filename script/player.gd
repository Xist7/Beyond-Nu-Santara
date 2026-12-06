extends CharacterBody2D

var SPEED = 160.0
var JUMP_VELOCITY = -360.0

@export var MAX_HP_PLAYER: int = 50

@onready var shoot_point: Marker2D = $Projectile
@onready var sprite = $AnimatedSprite2D
@onready var spawn_point: Vector2 = global_position
@onready var hp_bar: TextureProgressBar = $PlayerHP

var last_direction: float = 0.0
var CURRENT_HP_PLAYER: int
var can_shoot: bool = true
var is_knockedback : bool = false
var is_attacking: bool = false
var Projectile_Scene_p = preload("res://scene/p_projectile.tscn")
var Shoot_Cooldown = 0.7
var Projectile_Damage = 10
var MAX_JUMPS = 2
var jump_count: int = 0
var DOUBLE_JUMP_MULTIPLIER = 0.8
var ATTACK_ANIM_DURATION = 0.25  # sesuaikan dengan durasi animasi attack

var void_y: float = INF   # batas bawah level, diatur Game.gd. Lewat sini = jatuh ke void
var is_dead: bool = false
# tombol yang boleh dipakai (diatur Story.gd saat dialog / tutorial)
var allow_move: bool = true
var allow_jump: bool = true
var allow_shoot: bool = true

const JUMP_SFX = preload("res://asset/music/jump.wav")   # dari Wafi
const HURT_SFX = preload("res://asset/music/take damage.ogg")   # dari Wafi
var jump_player: AudioStreamPlayer
const DEATH_SFX = preload("res://asset/music/death/(char death).wav")
const KNOCKBACK_FORCE = Vector2(250, -200)
const BODY_CENTER = Vector2(0, -5)
const SHOOT_RADIUS = 10


func _ready() -> void:
	add_to_group("player")
	jump_player = AudioStreamPlayer.new()
	jump_player.stream = JUMP_SFX
	jump_player.bus = &"SFX"
	add_child(jump_player)
	CURRENT_HP_PLAYER = MAX_HP_PLAYER
	
	hp_bar.max_value = MAX_HP_PLAYER
	hp_bar.value = CURRENT_HP_PLAYER


func _physics_process(delta: float) -> void:

	if not is_on_floor():
		velocity += get_gravity() * delta

	if is_on_floor():
		jump_count = 0

	if Input.is_action_just_pressed("jump") and jump_count < MAX_JUMPS and not is_knockedback and allow_jump:
		if jump_count == 0:
			velocity.y = JUMP_VELOCITY
			jump_player.pitch_scale = 1.0
		else:
			velocity.y = JUMP_VELOCITY * DOUBLE_JUMP_MULTIPLIER
			jump_player.pitch_scale = 1.3   # double jump: nada lebih tinggi
		jump_player.play()
		jump_count += 1

	if not is_knockedback:
		var left := Input.is_action_pressed("move_left") and allow_move
		var right := Input.is_action_pressed("move_right") and allow_move
		var direction := 0.0
		if left:
			direction -= 1.0
		if right:
			direction += 1.0

		if direction != 0.0:
			last_direction = direction
			sprite.flip_h = direction < 0

		if direction != 0.0:
			velocity.x = direction * SPEED
		else:
			velocity.x = move_toward(velocity.x, 0, SPEED)

		if Input.is_action_just_pressed("shoot") and allow_shoot:
			shoot()

	_update_animation(abs(velocity.x) > 1.0)
	_update_shoot_point()
	move_and_slide()
	_check_fall_death()


# jatuh ke void: mati hanya kalau sudah lewat di bawah block paling bawah level
func _check_fall_death() -> void:
	if global_position.y > void_y:
		_fall_die()


func _fall_die() -> void:
	CURRENT_HP_PLAYER = 0
	hp_bar.value = 0
	die(true)


func _update_shoot_point() -> void:
	var aim := (get_global_mouse_position() - (global_position + BODY_CENTER)).normalized()
	shoot_point.position = BODY_CENTER + aim * SHOOT_RADIUS


func _update_animation(is_moving: bool) -> void:
	# Prioritas 0: Knockback → Idle
	if is_knockedback:
		if sprite.animation != "Idle":
			sprite.play("Idle")
		return

	if not sprite or not sprite.sprite_frames:
		return

	# Prioritas 1: Attack (mengunci animasi selama durasi attack)
	if is_attacking and sprite.sprite_frames.has_animation("Attack"):
		if sprite.animation != "Attack":
			sprite.play("Attack")
		return

	var target_anim := "Idle"

	# Prioritas 2: Di udara → Jump
	if not is_on_floor():
		target_anim = "Jump"
	# Prioritas 3: Di tanah + bergerak → walk
	elif is_moving and sprite.sprite_frames.has_animation("walk"):
		target_anim = "walk"

	if not sprite.sprite_frames.has_animation(target_anim):
		return

	if sprite.animation != target_anim:
		sprite.play(target_anim)


func take_damage(amount: int, damage_source_position: Vector2) -> void:
	# sudah mati, abaikan serangan berikutnya
	if is_dead:
		return
	CURRENT_HP_PLAYER -= amount
	# bar HP turun pelan, bukan langsung loncat
	if hp_tween:
		hp_tween.kill()
	hp_tween = create_tween()
	hp_tween.tween_property(hp_bar, "value", float(CURRENT_HP_PLAYER), 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if CURRENT_HP_PLAYER > 0:
		_hurt_flash()
		var game = get_tree().current_scene
		if game.has_method("play_sfx"):
			game.play_sfx(HURT_SFX)
	apply_knockback(damage_source_position)
	
	if CURRENT_HP_PLAYER <= 0:
		die()


var hp_tween: Tween
var hurt_tween: Tween

# kena hit: badan berkedip merah 2x
func _hurt_flash() -> void:
	var spr = $AnimatedSprite2D
	if hurt_tween:
		hurt_tween.kill()
	hurt_tween = create_tween()
	for i in 2:
		hurt_tween.tween_property(spr, "modulate", Color(1, 0.25, 0.25), 0.06)
		hurt_tween.tween_property(spr, "modulate", Color.WHITE, 0.1)


func die(fell: bool = false) -> void:
	if is_dead:
		return
	is_dead = true
	set_physics_process(false)
	velocity = Vector2.ZERO
	var game = get_tree().current_scene
	if game.has_method("play_sfx"):
		game.play_sfx(DEATH_SFX)
	await _play_death_animation(fell)
	get_tree().current_scene.show_death_menu()


# animasi mati: layar bergetar, kedip merah, terpental lalu memudar
func _play_death_animation(fell: bool) -> void:
	_shake_camera(3.0, 0.3)

	var tw = create_tween()
	for i in 3:
		tw.tween_property(sprite, "modulate", Color(1, 0.2, 0.2), 0.08)
		tw.tween_property(sprite, "modulate", Color.WHITE, 0.08)

	# kalau mati karena jatuh, tidak perlu terpental
	if not fell:
		tw.tween_property(self, "position:y", position.y - 20, 0.2) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(self, "position:y", position.y + 10, 0.3) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(sprite, "modulate:a", 0.0, 0.3)

	await tw.finished


func _shake_camera(strength: float, duration: float) -> void:
	var cam = get_node_or_null("Camera2D")
	if cam == null:
		return
	var tw = create_tween()
	for i in 6:
		var shake = Vector2(randf_range(-strength, strength), randf_range(-strength, strength))
		tw.tween_property(cam, "offset", shake, duration / 6)
	tw.tween_property(cam, "offset", Vector2.ZERO, 0.05)


func respawn() -> void:
	is_dead = false
	sprite.modulate = Color.WHITE
	CURRENT_HP_PLAYER = MAX_HP_PLAYER
	hp_bar.value = CURRENT_HP_PLAYER
	velocity = Vector2.ZERO
	global_position = spawn_point


func apply_knockback(source_pos: Vector2) -> void:
	is_knockedback = true
	var direction_x = 1.2 if global_position.x < source_pos.x else -1.2
	velocity.x = KNOCKBACK_FORCE.x * -direction_x
	velocity.y = KNOCKBACK_FORCE.y
	await get_tree().create_timer(0.20).timeout
	is_knockedback = false


func shoot() -> void:
	if not can_shoot:
		return
	can_shoot = false

	var origin := shoot_point.global_position
	var shoot_direction := (get_global_mouse_position() - (global_position + BODY_CENTER)).normalized()

	if shoot_direction.x != 0:
		last_direction = sign(shoot_direction.x)
		sprite.flip_h = shoot_direction.x < 0

	# --- Animasi Attack ---
	is_attacking = true
	if sprite.sprite_frames and sprite.sprite_frames.has_animation("attack"):
		sprite.play("attack")

	var bullet = Projectile_Scene_p.instantiate()
	bullet.direction = shoot_direction
	bullet.damage = Projectile_Damage
	bullet.rotation = shoot_direction.angle()
	bullet.global_position = origin
	get_tree().current_scene.add_child(bullet)
	$ShootSFX.play()

	# Selesai animasi attack
	await get_tree().create_timer(ATTACK_ANIM_DURATION).timeout
	is_attacking = false

	# Cooldown shoot
	await get_tree().create_timer(Shoot_Cooldown).timeout
	can_shoot = true


func apply_upgrade(upgrade_id: String) -> void:
	match upgrade_id:
		"max_hp":
			MAX_HP_PLAYER += 90
			CURRENT_HP_PLAYER += 90
			hp_bar.max_value = MAX_HP_PLAYER
			hp_bar.value = CURRENT_HP_PLAYER

		"damage":
			Projectile_Damage += 15

		"attack_speed":
			Shoot_Cooldown = max(0.2, Shoot_Cooldown - 0.15)

		"movement_speed":
			SPEED += 60

		"jump":
			JUMP_VELOCITY -= 30

