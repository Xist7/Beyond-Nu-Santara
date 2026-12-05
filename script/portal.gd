extends Area2D

# kalau diisi, portal baru muncul setelah boss ini mati
@export var boss: Node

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
	if body.is_in_group("player"):
		var game = get_tree().current_scene
		var next_level = game.current_level + 1
		game.call_deferred("change_level", next_level, body)
