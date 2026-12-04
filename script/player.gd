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

const KNOCKBACK_FORCE = Vector2(250, -200)
const BODY_CENTER = Vector2(0, -5)
const SHOOT_RADIUS = 10


func _ready() -> void:
	add_to_group("player")
	CURRENT_HP_PLAYER = MAX_HP_PLAYER
	
	hp_bar.max_value = MAX_HP_PLAYER
	hp_bar.value = CURRENT_HP_PLAYER


func _physics_process(delta: float) -> void:

	if not is_on_floor():
		velocity += get_gravity() * delta

	if is_on_floor():
		jump_count = 0

	if Input.is_action_just_pressed("jump") and jump_count < MAX_JUMPS and not is_knockedback:
		if jump_count == 0:
			velocity.y = JUMP_VELOCITY
		else:
			velocity.y = JUMP_VELOCITY * DOUBLE_JUMP_MULTIPLIER
		jump_count += 1

	if not is_knockedback:
		var left := Input.is_action_pressed("move_left")
		var right := Input.is_action_pressed("move_right")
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

		if Input.is_action_just_pressed("shoot"):
			shoot()

	_update_animation(abs(velocity.x) > 1.0)
	_update_shoot_point()
	move_and_slide()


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
	CURRENT_HP_PLAYER -= amount
	hp_bar.value = CURRENT_HP_PLAYER
	apply_knockback(damage_source_position)
	
	if CURRENT_HP_PLAYER <= 0:
		die()


func die() -> void:
	set_physics_process(false)
	get_tree().current_scene.show_death_menu()


func respawn() -> void:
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
			MAX_HP_PLAYER += 20
			CURRENT_HP_PLAYER += 20
			hp_bar.max_value = MAX_HP_PLAYER
			hp_bar.value = CURRENT_HP_PLAYER

		"damage":
			Projectile_Damage += 10

		"attack_speed":
			Shoot_Cooldown = max(0.2, Shoot_Cooldown - 0.15)

		"movement_speed":
			SPEED += 30

		"heal":
			CURRENT_HP_PLAYER = min(CURRENT_HP_PLAYER + 30, MAX_HP_PLAYER)
			hp_bar.value = CURRENT_HP_PLAYER

		"jump":
			JUMP_VELOCITY -= 100
