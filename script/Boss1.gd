extends CharacterBody2D

@export var move_speed: float = 120.0
@export var move_distance: float = 120.0
@export var Max_HP_boss: int = 200
@export var damage: int = 10
@export var jump_force: float = 350.0
@export var charge_speed: float = 350.0
@export var charge_duration: float = 0.8
@export var windup_duration: float = 1.0

var current_HP: int
var start_x: float
var direction: float = 1.0
var can_damage: bool = true
var is_dead: bool = false

const DIE_SFX = preload("res://asset/sounds/explosion.wav")
const DIE_SHEET = preload("res://asset/sprites/Boss/Blue_Golem/Golem_1_die.png")
const DIE_FRAME_SIZE = Vector2(90, 64)

enum BossState {PATROL, JUMP, WINDUP, CHARGE}
var state: BossState = BossState.PATROL
var action_timer: float = 1.0
var state_timer: float = 0.0
var gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")

@onready var hp_bar: TextureProgressBar = $Boss1HP
@onready var sprite = $AnimatedSprite2D

func _ready() -> void:
	start_x = global_position.x
	current_HP = Max_HP_boss
	hp_bar.max_value = Max_HP_boss
	hp_bar.value = current_HP

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y += gravity * delta
	var phase_two = current_HP <= Max_HP_boss * 0.5
	
	if not phase_two:
		state = BossState.PATROL
		velocity.x = direction * move_speed
	else:
		match state:
			BossState.PATROL:
				velocity.x = direction * move_speed
				action_timer -= delta
				if action_timer <= 0.0 and is_on_floor():
					var action = randi_range(0, 1)
					if action == 0:
						state = BossState.JUMP
						velocity.y = - jump_force
					else:
						var player = get_tree().get_first_node_in_group("player")
						if player:
							direction = sign(player.global_position.x - global_position.x)
							if direction == 0:
								direction = 1.0
						state = BossState.WINDUP
						state_timer = windup_duration

			BossState.JUMP:
				velocity.x = direction * move_speed

			BossState.WINDUP:
				velocity.x = 0.0
				sprite.pause()
				state_timer -= delta
				# kedip merah sebagai aba-aba
				sprite.modulate = Color(1, 0.4, 0.4) if int(state_timer * 10) % 2 == 0 else Color(1, 1, 1)
				if state_timer <= 0.0:
					sprite.modulate = Color(1, 1, 1)
					sprite.play()
					state = BossState.CHARGE
					state_timer = charge_duration

			BossState.CHARGE:
				velocity.x = direction * charge_speed
				state_timer -= delta
				if state_timer <= 0.0:
					state = BossState.PATROL
					action_timer = 0.8
	
	move_and_slide()
	if is_on_wall():
		if state == BossState.CHARGE:
			state = BossState.PATROL
			action_timer = 0.8
		direction *= -1.0
	
	if state == BossState.JUMP and is_on_floor() and velocity.y >= 0.0:
		state = BossState.PATROL
		action_timer = 0.8
	sprite.flip_h = direction < 0

func take_damage(amount: int, damage_source_position: Vector2 = Vector2.ZERO) -> void:
	if is_dead:
		return
	# kedip merah saat kena
	sprite.modulate = Color(1, 0.4, 0.4)
	create_tween().tween_property(sprite, "modulate", Color.WHITE, 0.15)
	current_HP = max(0, current_HP - amount)
	hp_bar.value = current_HP
	if current_HP <= 0:
		die()

# animasi mati pakai sprite Golem_1_die (13 frame), baru setelah itu kartu upgrade muncul
func die() -> void:
	if is_dead:
		return
	is_dead = true
	var game_node = get_tree().current_scene
	if game_node.has_method("play_sfx"):
		game_node.play_sfx(DIE_SFX)
	set_physics_process(false)
	velocity = Vector2.ZERO
	can_damage = false
	$CollisionShape2D.set_deferred("disabled", true)
	$Area2D.set_deferred("monitoring", false)
	hp_bar.visible = false
	sprite.modulate = Color.WHITE

	if not sprite.sprite_frames.has_animation("Die"):
		sprite.sprite_frames.add_animation("Die")
		sprite.sprite_frames.set_animation_loop("Die", false)
		sprite.sprite_frames.set_animation_speed("Die", 10)
		var count := int(DIE_SHEET.get_width() / DIE_FRAME_SIZE.x)
		for i in count:
			var frame := AtlasTexture.new()
			frame.atlas = DIE_SHEET
			frame.region = Rect2(Vector2(i * DIE_FRAME_SIZE.x, 0), DIE_FRAME_SIZE)
			sprite.sprite_frames.add_frame("Die", frame)
	sprite.play("Die")
	await sprite.animation_finished

	var tw = create_tween()
	tw.tween_property(sprite, "modulate:a", 0.0, 0.4)
	await tw.finished

	var player = get_tree().get_first_node_in_group("player")
	var game = get_tree().current_scene
	if player and game.has_method("show_upgrade_choices"):
		game.call_deferred("show_upgrade_choices", player)
	queue_free()
	

func _on_area_2d_body_entered(body: Node2D) -> void:
	if body.is_in_group("player") and can_damage:
		if body.has_method("take_damage"):
			body.take_damage(damage, global_position)
			start_damage_cooldown()

func start_damage_cooldown() -> void:
	can_damage = false
	await get_tree().create_timer(0.6).timeout
	can_damage = true
	for body in $Area2D.get_overlapping_bodies():
		if body.is_in_group("player"):
			_on_area_2d_body_entered(body)
