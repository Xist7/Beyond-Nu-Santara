extends Area2D

@export var beam_length: float = 1200.0
@export var beam_width: float = 20.0
@export var damage: float = 10.0
@export var duration: float = 0.8
@export var grow_time: float = 0.45   # laser memanjang dulu dari mulut naga, biar kelihatan arahnya

@export_group("Visual")
@export var outer_color := Color("1f4fd8")
@export var mid_color := Color("5ec8ff")
@export var core_color := Color.WHITE
@export var flicker_interval: float = 0.05

@onready var collision: CollisionShape2D = $CollisionShape2D

var boss: Node2D
var hit_registered := false
var is_setup := false
var flicker_timer := 0.0
var current_length := 0.0


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	monitoring = false
	collision.disabled = true


func setup(boss_node: Node2D, direction: Vector2) -> void:
	boss = boss_node
	global_rotation = direction.angle()

	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(beam_length, beam_width)

	collision.shape = rectangle
	_set_length(0.0)

	is_setup = true
	queue_redraw()


func activate() -> void:
	monitoring = true
	collision.set_deferred("disabled", false)

	var tw := create_tween()
	tw.tween_method(_set_length, 0.0, beam_length, grow_time)
	await get_tree().create_timer(grow_time + duration).timeout

	queue_free()


# panjang laser saat ini: gambar dan area kena ikut memanjang
func _set_length(length: float) -> void:
	current_length = length
	var rect := collision.shape as RectangleShape2D
	rect.size = Vector2(max(length, 1.0), beam_width)
	collision.position = Vector2(length / 2.0, 0)
	queue_redraw()


func _process(delta: float) -> void:
	flicker_timer += delta

	if flicker_timer >= flicker_interval:
		flicker_timer = 0.0
		queue_redraw()


func _draw() -> void:
	if not is_setup or current_length < 2.0:
		return

	var w := beam_width * randf_range(0.92, 1.0)

	
	_draw_capsule(0.0, current_length, w, outer_color)
	_draw_capsule(min(4.0, current_length), max(current_length - 3.0, 4.0), w * 0.75, mid_color)
	_draw_capsule(min(10.0, current_length), max(current_length - 7.0, 10.0), w * 0.48, core_color)

	_draw_tail()
	_draw_muzzle_ring()
	_draw_lightning(-1.0)
	_draw_lightning(1.0)


func _draw_capsule(start_x: float, end_x: float, width: float, color: Color) -> void:
	var radius := width / 2.0
	var tip := Vector2(end_x - radius, 0)

	draw_line(Vector2(start_x, 0), tip, color, width)
	draw_circle(tip, radius, color)


func _draw_tail() -> void:
	for i in range(-2, 3):
		var y := i * beam_width * 0.17
		var start_x := -randf_range(15.0, 45.0)
		var color := core_color if i == 0 else mid_color

		draw_line(Vector2(start_x, y), Vector2(12, y), color, beam_width * 0.08)


func _draw_muzzle_ring() -> void:
	draw_set_transform(Vector2(30, 0), 0.0, Vector2(0.55, 1.0))

	draw_arc(Vector2.ZERO, beam_width * 1.1, -2.3, 2.3, 24, outer_color, 8.0)
	draw_arc(Vector2.ZERO, beam_width * 1.0, -1.9, 1.9, 24, mid_color, 4.0)

	draw_set_transform(Vector2.ZERO)


func _draw_lightning(side: float) -> void:
	var points := PackedVector2Array()
	var x := 0.0
	var end_x := current_length * 0.4

	while x <= end_x:
		var y := side * beam_width * randf_range(0.45, 0.95)
		points.append(Vector2(x, y))
		x += randf_range(12.0, 28.0)

	if points.size() >= 2:
		draw_polyline(points, core_color, 2.0)


func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return

	if hit_registered:
		return

	hit_registered = true

	if body.has_method("take_damage"):
		body.take_damage(damage, global_position)

	if is_instance_valid(boss):
		boss.call("on_beam_hit", self)
