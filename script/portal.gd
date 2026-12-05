extends Area2D

# kalau diisi, portal baru muncul setelah boss ini mati
@export var boss: Node

var entering := false

const ENTER_SFX = preload("res://asset/music/shoot/678372__msx2plus__a-nice-big-zippy-zap.wav")
const EXIT_SFX = preload("res://asset/sounds/power_up.wav")

func _ready() -> void:
	if boss:
		visible = false
		set_deferred("monitoring", false)
		boss.tree_exited.connect(_activate)


# portal muncul: membesar dari kecil sambil berkedip terang
func _activate() -> void:
	if not is_inside_tree():
		return
	visible = true
	monitoring = true
	var sprite = $AnimatedSprite2D
	var normal_scale = sprite.scale
	sprite.scale = Vector2.ZERO
	modulate = Color(2, 2, 2)
	var tw = create_tween()
	tw.tween_property(sprite, "scale", normal_scale, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "modulate", Color.WHITE, 0.8)


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player") and not entering:
		entering = true
		_enter_portal(body)


# player tersedot ke portal: mengecil sambil berputar, layar memutih, lalu pindah level
func _enter_portal(player: Node2D) -> void:
	var game = get_tree().current_scene
	var next_level = game.current_level + 1
	var sprite: Node2D = player.get_node("AnimatedSprite2D")
	var normal_scale = sprite.scale

	player.set_physics_process(false)
	player.velocity = Vector2.ZERO
	if game.has_method("play_sfx"):
		game.play_sfx(ENTER_SFX)

	# layar putih di atas semua (HUD)
	var layer := CanvasLayer.new()
	layer.layer = 50
	var flash := ColorRect.new()
	flash.color = Color(1, 1, 1, 0)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(flash)
	game.add_child(layer)

	var center = $AnimatedSprite2D.global_position
	var tw = create_tween()
	tw.tween_property(player, "global_position", center, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(sprite, "scale", Vector2.ZERO, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(sprite, "rotation", TAU * 2, 0.5)
	tw.parallel().tween_property(sprite, "modulate", Color(0.6, 0.9, 2.0), 0.5)
	tw.tween_property(flash, "color:a", 1.0, 0.2)
	await tw.finished

	# pindah level selagi layar putih
	game.change_level(next_level, player)
	sprite.rotation = 0.0

	# portal keluar muncul di titik spawn level baru (cuma gambar, tidak bisa dimasuki)
	var exit_portal: AnimatedSprite2D = $AnimatedSprite2D.duplicate()
	var portal_scale = exit_portal.scale
	exit_portal.scale = Vector2.ZERO
	exit_portal.modulate = Color.WHITE
	game.add_child(exit_portal)
	game.move_child(exit_portal, player.get_index())   # digambar di belakang player
	exit_portal.global_position = player.global_position + Vector2(0, -6)
	exit_portal.play()

	# semua tween di bawah milik node yang aktif di level baru (portal ini ikut nonaktif)
	var fade = layer.create_tween()
	fade.tween_property(flash, "color:a", 0.0, 0.3)
	fade.tween_callback(layer.queue_free)

	# 1. portal keluar membuka
	if game.has_method("play_sfx"):
		game.play_sfx(EXIT_SFX)
	var out = exit_portal.create_tween()
	out.tween_property(exit_portal, "scale", portal_scale, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# 2. player keluar: membesar dari kecil sambil berputar balik
	out.tween_property(sprite, "scale", normal_scale, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	out.parallel().tween_property(sprite, "rotation", -TAU, 0.4)
	out.parallel().tween_property(sprite, "modulate", Color.WHITE, 0.4)
	await out.finished
	sprite.rotation = 0.0
	player.set_physics_process(true)

	# 3. portal keluar menutup lalu hilang
	var close = exit_portal.create_tween()
	close.tween_interval(0.3)
	close.tween_property(exit_portal, "scale", Vector2.ZERO, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	close.tween_callback(exit_portal.queue_free)
	entering = false
