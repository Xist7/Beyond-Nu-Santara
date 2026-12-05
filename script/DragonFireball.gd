extends Area2D

# peluru semburan naga: bola energi biru, terbang lurus menembus block, kena player = damage

var direction: Vector2 = Vector2.RIGHT
var speed: float = 220.0
var damage: int = 8
var lifetime: float = 6.0
var shooter: Node = null

func _ready() -> void:
	# collision bulat
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 6.0
	shape.shape = circle
	add_child(shape)

	# gambar bola energi: cahaya luar transparan, badan biru, inti putih
	var glow := _make_circle(12.0, Color(0.2, 0.6, 1.0, 0.35))
	add_child(glow)
	add_child(_make_circle(7.0, Color(0.3, 0.75, 1.0)))
	add_child(_make_circle(3.5, Color(0.9, 0.97, 1.0)))

	# cahaya luar berdenyut
	var pulse = glow.create_tween().set_loops()
	pulse.tween_property(glow, "scale", Vector2(1.3, 1.3), 0.15)
	pulse.tween_property(glow, "scale", Vector2.ONE, 0.15)

	body_entered.connect(_on_body_entered)

	# hilang sendiri kalau terlalu lama terbang
	get_tree().create_timer(lifetime).timeout.connect(queue_free)


func _physics_process(delta: float) -> void:
	position += direction * speed * delta


func _on_body_entered(body: Node) -> void:
	# hanya kena player; block dan naga ditembus
	if body.is_in_group("player"):
		if body.has_method("take_damage"):
			body.take_damage(damage, global_position)
		queue_free()


func _make_circle(radius: float, color: Color) -> Polygon2D:
	var poly := Polygon2D.new()
	var points := PackedVector2Array()
	for i in 16:
		points.append(Vector2.RIGHT.rotated(TAU * i / 16) * radius)
	poly.polygon = points
	poly.color = color
	return poly
