
extends Area2D

@export var speed: float = 700.0
@export var damage: int = 20
@export var lifetime: float = 1.5

var direction: Vector2 = Vector2.RIGHT
var elapsed_time: float = 0.0


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	global_position += direction * speed * delta

	elapsed_time += delta

	if elapsed_time >= lifetime:
		queue_free()


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player") and body.has_method("take_damage"):
		body.take_damage(damage, global_position)
		queue_free()
