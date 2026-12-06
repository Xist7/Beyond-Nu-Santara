
extends Area2D

@export var damage: int = 20
@export var warning_time: float = 0.8
@export var explosion_time: float = 0.2
@export var radius: float = 45.0

@onready var warning_circle: Line2D = $WarningCircle
@onready var collision_shape: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	collision_shape.disabled = true

	var points = PackedVector2Array()

	for i in range(33):
		var angle = TAU * i / 32
		points.append(Vector2(cos(angle), sin(angle)) * radius)

	warning_circle.points = points

	await get_tree().create_timer(warning_time).timeout

	if not is_inside_tree():
		return

	warning_circle.visible = false
	collision_shape.disabled = false

	await get_tree().create_timer(explosion_time).timeout

	if is_inside_tree():
		queue_free()


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player") and body.has_method("take_damage"):
		body.take_damage(damage, global_position)
