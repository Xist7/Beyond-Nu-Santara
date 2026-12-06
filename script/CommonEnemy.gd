extends CharacterBody2D
@export var move_speed: float = 50
@export var move_distance: float = 20
@export var Max_HP: int = 20
@export var damage: int = 5

var current_HP: int
var start_x: float
var direction: float = 1.0
var can_damage: bool = true
var can_turn: bool = true
var is_dead: bool = false

const DIE_SFX = preload("res://asset/sounds/hurt.wav")
const SLIME_COLOR = Color(0.85, 0.3, 0.45)   # warna cipratan lendir

@onready var hp_bar: TextureProgressBar = $CommonEnemyHP
@onready var sprite = $AnimatedSprite2D
@onready var FloorCheck: RayCast2D = $FloorCheck

func _ready() -> void:
	start_x = global_position.x
	# permukaan bergelombang (awan stage 3) tetap dianggap lantai, bukan dinding
	floor_max_angle = deg_to_rad(60)
	floor_snap_length = 6.0
	current_HP = Max_HP
	hp_bar.max_value = Max_HP
	hp_bar.value = current_HP
	hp_bar.visible = false   # bar baru muncul saat kena tembak
	
func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta
	# sensor lantai mulai dari tengah badan (bukan dari kaki), supaya tidak mulai di dalam tile
	FloorCheck.position = Vector2(0, 6)
	FloorCheck.target_position = Vector2(8 * direction, 14)
	FloorCheck.force_raycast_update()
	velocity.x = direction * move_speed
	move_and_slide()
	
	# berbalik hanya di ujung platform, atau kalau benar-benar tertahan dinding
	var blocked := is_on_wall() and absf(get_real_velocity().x) < 5.0
	if can_turn and (!FloorCheck.is_colliding() or blocked):
		can_turn = false
		direction *= -1.0
		sprite.flip_h = direction < 0
		await get_tree().create_timer(0.2).timeout
		can_turn = true
	
	
func take_damage(amount: int, damage_source_position: Vector2 = Vector2.ZERO) -> void:
	if is_dead:
		return
	current_HP = max(0, current_HP-amount)
	hp_bar.value=current_HP
	if current_HP<=0:
		die()
	else:
		_show_hp_bar()
		# kedip putih saat kena
		sprite.modulate = Color(3, 3, 3)
		create_tween().tween_property(sprite, "modulate", Color.WHITE, 0.12)

# animasi mati: kedip putih, gepeng, cipratan lendir, lalu memudar
func die() -> void:
	if is_dead:
		return
	is_dead = true
	_play_sfx(DIE_SFX)
	set_physics_process(false)
	can_damage = false
	$CollisionShape2D.set_deferred("disabled", true)
	$Area2D.set_deferred("monitoring", false)
	hp_bar.visible = false
	# frame slime merah dari sheet (kolom 3, baris 3) sebagai pose mati
	var sheet: Texture2D = sprite.sprite_frames.get_frame_texture(sprite.animation, 0).atlas
	var dead_frame := AtlasTexture.new()
	dead_frame.atlas = sheet
	dead_frame.region = Rect2(48, 48, 24, 24)
	if not sprite.sprite_frames.has_animation("Die"):
		sprite.sprite_frames.add_animation("Die")
		sprite.sprite_frames.add_frame("Die", dead_frame)
	sprite.play("Die")

	_splash()

	var normal_scale = sprite.scale
	var tw = create_tween()
	tw.tween_interval(0.15)   # tahan sebentar di frame merah
	# gepeng melebar ke samping
	tw.tween_property(sprite, "scale", Vector2(normal_scale.x * 1.6, normal_scale.y * 0.25), 0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(sprite, "position:y", sprite.position.y + 4, 0.15)
	# memudar
	tw.tween_property(sprite, "modulate:a", 0.0, 0.35)
	tw.tween_callback(queue_free)


# butiran lendir terlempar ke segala arah lalu jatuh
func _splash() -> void:
	for i in 8:
		var drop := Polygon2D.new()
		var r := randf_range(1.0, 2.0)
		drop.polygon = PackedVector2Array([Vector2(-r, -r), Vector2(r, -r), Vector2(r, r), Vector2(-r, r)])
		drop.color = SLIME_COLOR
		drop.position = sprite.position
		add_child(drop)

		var angle := randf_range(-PI, 0)   # ke atas, menyebar
		var dist := randf_range(8, 16)
		var peak := drop.position + Vector2(cos(angle), sin(angle)) * dist
		var land := peak + Vector2(cos(angle) * 4, 10)

		var tw := drop.create_tween()
		tw.tween_property(drop, "position", peak, 0.18).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(drop, "position", land, 0.25).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw.parallel().tween_property(drop, "modulate:a", 0.0, 0.25)

func _on_area_2d_body_entered(body: Node2D) -> void:
	if body.is_in_group("player") and can_damage:
		if body.has_method("take_damage"):
			body.take_damage(damage, global_position)

func start_damage_cooldown() -> void:
	can_damage = false
	await get_tree().create_timer(0.6).timeout
	can_damage = true
	for body in $Area2D.get_overlapping_bodies():
		if body.is_in_group("player"):
			_on_area_2d_body_entered(body)


func _play_sfx(stream: AudioStream) -> void:
	var game = get_tree().current_scene
	if game.has_method("play_sfx"):
		game.play_sfx(stream)


# bar HP muncul saat kena, lalu memudar lagi kalau 10 detik tidak kena
var hp_bar_tween: Tween

func _show_hp_bar() -> void:
	if hp_bar_tween:
		hp_bar_tween.kill()
	hp_bar.visible = true
	hp_bar.modulate.a = 1.0
	hp_bar_tween = create_tween()
	hp_bar_tween.tween_interval(10.0)
	hp_bar_tween.tween_property(hp_bar, "modulate:a", 0.0, 0.4)
	hp_bar_tween.tween_callback(hp_bar.hide)
