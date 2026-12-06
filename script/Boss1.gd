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

# suara serangan (sementara pakai aset yang ada, nanti bisa diganti punya Wafi)
const JUMP_SFX = preload("res://asset/sounds/jump.wav")
const LAND_SFX = preload("res://asset/sounds/explosion.wav")
const WINDUP_SFX = preload("res://asset/sounds/hurt.wav")
const CHARGE_SFX = preload("res://asset/music/shoot/435496__etcd_09__zap-clap.wav")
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
	# player tidak bisa mendorong / menginjak golem sampai jatuh:
	# badan keduanya saling tembus (damage tetap lewat Area2D)
	var player = get_tree().get_first_node_in_group("player")
	if player:
		add_collision_exception_with(player)
		player.add_collision_exception_with(self)


# batas kiri-kanan lantai arena, dicari sekali di awal
var arena_left := -INF
var arena_right := INF
var arena_floor_y := INF

# dipanggil saat golem pertama kali berdiri di lantai (tile level baru aktif saat level dibuka)
var arena_checked := false

func _find_arena_edges() -> void:
	var body: CollisionShape2D = $CollisionShape2D
	var radius: float = body.shape.radius if body.shape is CircleShape2D else 16.0
	var y := body.global_position.y
	arena_floor_y = global_position.y
	var space := get_world_2d().direct_space_state
	var has_floor := func(x: float) -> bool:
		var q := PhysicsRayQueryParameters2D.create(Vector2(x, y), Vector2(x, y + radius + 24.0))
		q.exclude = [get_rid()]
		return not space.intersect_ray(q).is_empty()
	var x0 := body.global_position.x
	if not has_floor.call(x0):
		return
	arena_checked = true
	var l := x0
	while has_floor.call(l - 4.0) and l > x0 - 3000.0:
		l -= 4.0
	var r := x0
	while has_floor.call(r + 4.0) and r < x0 + 3000.0:
		r += 4.0
	var off := body.global_position.x - global_position.x
	arena_left = l + radius - off
	arena_right = r - radius - off


func _physics_process(delta: float) -> void:
	if not arena_checked and is_on_floor():
		_find_arena_edges()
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
						_sfx(JUMP_SFX, 0.6)
					else:
						_face_player()
						state = BossState.WINDUP
						state_timer = windup_duration
						_show_warning()
						_sfx(WINDUP_SFX, 0.5)

			BossState.JUMP:
				# di udara: kalau di depan tidak ada lantai sama sekali, berhenti maju
				velocity.x = direction * move_speed if _floor_ahead(400.0) else 0.0

			BossState.WINDUP:
				velocity.x = 0.0
				sprite.pause()
				# arah sudah dikunci saat mulai ancang-ancang; tidak ikut berbalik
				state_timer -= delta
				# kedip merah sebagai aba-aba
				sprite.modulate = Color(1, 0.4, 0.4) if int(state_timer * 10) % 2 == 0 else Color(1, 1, 1)
				if state_timer <= 0.0:
					_hide_warning()
					sprite.modulate = Color(1, 1, 1)
					sprite.play()
					state = BossState.CHARGE
					state_timer = charge_duration
					_sfx(CHARGE_SFX, 0.6)

			BossState.CHARGE:
				velocity.x = direction * charge_speed
				state_timer -= delta
				if state_timer <= 0.0:
					state = BossState.PATROL
					action_timer = 0.8
	
	# ujung platform: jangan terjun keluar arena
	if is_on_floor() and state != BossState.JUMP and state != BossState.WINDUP and not _floor_ahead():
		velocity.x = 0.0
		if state == BossState.CHARGE:
			state = BossState.PATROL
			action_timer = 0.8
		direction *= -1.0

	move_and_slide()
	# pengaman terakhir: tidak boleh keluar dari lantai arena / jatuh
	if global_position.x < arena_left or global_position.x > arena_right:
		global_position.x = clamp(global_position.x, arena_left, arena_right)
		velocity.x = 0.0
		if state == BossState.CHARGE:
			state = BossState.PATROL
			action_timer = 0.8
		direction = 1.0 if global_position.x <= arena_left else -1.0
	if global_position.y > arena_floor_y + 200.0:
		global_position = Vector2(clamp(global_position.x, arena_left, arena_right), arena_floor_y)
		velocity = Vector2.ZERO
	if is_on_wall() and state != BossState.WINDUP:
		if state == BossState.CHARGE:
			state = BossState.PATROL
			action_timer = 0.8
		direction *= -1.0
	
	if state == BossState.JUMP and is_on_floor() and velocity.y >= 0.0:
		state = BossState.PATROL
		_sfx(LAND_SFX, 0.7, -6.0)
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
	_hide_warning()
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


# putar suara serangan lewat Game.play_sfx (nada & volume bisa diatur)
func _sfx(stream: AudioStream, pitch: float = 1.0, volume_db: float = 0.0) -> void:
	var game = get_tree().current_scene
	if game and game.has_method("play_sfx"):
		game.play_sfx(stream, pitch, volume_db)


# cek ada lantai sedikit di depan kaki golem (arah jalan sekarang)
func _floor_ahead(depth: float = 24.0) -> bool:
	var body: CollisionShape2D = $CollisionShape2D
	var radius: float = body.shape.radius if body.shape is CircleShape2D else 16.0
	var from := body.global_position + Vector2(direction * (radius + 6.0), 0)
	var to := from + Vector2(0, radius + depth)
	var query := PhysicsRayQueryParameters2D.create(from, to)
	query.exclude = [get_rid()]
	return not get_world_2d().direct_space_state.intersect_ray(query).is_empty()


# tanda ⚠ berkedip di atas kepala golem selama ancang-ancang sruduk
var warning_sign: Node2D
var warning_layer: CanvasLayer

func _show_warning() -> void:
	_hide_warning()
	if warning_layer == null:
		warning_layer = CanvasLayer.new()
		add_child(warning_layer)
	warning_sign = _make_warning_sign()
	warning_sign.scale = Vector2(2.5, 2.5)
	warning_layer.add_child(warning_sign)
	_update_warning_position()
	var blink = warning_sign.create_tween().set_loops()
	blink.tween_property(warning_sign, "modulate:a", 0.15, 0.1)
	blink.tween_property(warning_sign, "modulate:a", 1.0, 0.1)


# tanda di layar: di atas kepala golem; kalau golem di luar layar, tempel di pinggir layar
func _update_warning_position() -> void:
	var screen_size = get_viewport().get_visible_rect().size
	var screen_pos = get_viewport().get_canvas_transform() * to_global($CollisionShape2D.position + Vector2(0, -46))
	var margin = 40.0
	screen_pos.x = clamp(screen_pos.x, margin, screen_size.x - margin)
	screen_pos.y = clamp(screen_pos.y, margin, screen_size.y - margin)
	warning_sign.position = screen_pos


func _process(_delta: float) -> void:
	if is_instance_valid(warning_sign):
		_update_warning_position()


# level golem disembunyikan (pindah level): tanda ikut hilang
func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and warning_layer:
		warning_layer.visible = is_visible_in_tree()


func _hide_warning() -> void:
	if is_instance_valid(warning_sign):
		warning_sign.queue_free()
	warning_sign = null


# segitiga kuning dengan tanda seru (sama seperti punya naga)
func _make_warning_sign() -> Node2D:
	var root := Node2D.new()
	var parts = [
		[[Vector2(0, -14), Vector2(13, 9), Vector2(-13, 9)], Color(0.25, 0.1, 0.0)],
		[[Vector2(0, -11), Vector2(10, 7), Vector2(-10, 7)], Color(1, 0.85, 0.1)],
		[[Vector2(-1.5, -6), Vector2(1.5, -6), Vector2(1.5, 1), Vector2(-1.5, 1)], Color.BLACK],
		[[Vector2(-1.5, 3), Vector2(1.5, 3), Vector2(1.5, 5.5), Vector2(-1.5, 5.5)], Color.BLACK],
	]
	for part in parts:
		var poly := Polygon2D.new()
		poly.polygon = PackedVector2Array(part[0])
		poly.color = part[1]
		root.add_child(poly)
	return root


func _face_player() -> void:
	var player = get_tree().get_first_node_in_group("player")
	if player:
		var dx: float = player.global_position.x - global_position.x
		if abs(dx) > 2.0:
			direction = sign(dx)
