extends StaticBody2D

@export var damage_amount: int = 10  
var can_damage: bool = true

# titik ujung bawah gambar paku (relatif ke node Spike)
const FOOT_OFFSET = Vector2(9, 19)
const MAX_SNAP = 24.0   # paku hanya digeser kalau block-nya dekat
const SINK = 3.0        # paku sedikit "tertanam", karena gambar platform mulai sedikit di bawah collision

func _ready() -> void:
	_snap_to_floor()

# paku ditaruh manual di editor, jadi kadang melayang/tenggelam sedikit.
# cari block TileLayer tepat di bawah paku, lalu tempelkan paku di atasnya
func _snap_to_floor() -> void:
	var tiles := get_parent().get_node_or_null("TileLayer") as TileMapLayer
	if tiles == null or tiles.tile_set == null:
		return
	var half_tile := tiles.tile_set.tile_size.y / 2.0
	var foot := global_position + FOOT_OFFSET
	var cell := tiles.local_to_map(tiles.to_local(foot - Vector2(0, 4)))
	for i in 3:
		var c := cell + Vector2i(0, i)
		if tiles.get_cell_source_id(c) == -1:
			continue
		# permukaan block = batas atas collision tile (gambar platform tidak mulai dari atas kotak tile)
		var surface := -half_tile
		var data := tiles.get_cell_tile_data(c)
		if data and data.get_collision_polygons_count(0) > 0:
			surface = INF
			for p in data.get_collision_polygon_points(0, 0):
				surface = min(surface, p.y)
		var top := tiles.to_global(tiles.map_to_local(c) + Vector2(0, surface))
		var shift := top.y + SINK - foot.y
		if abs(shift) <= MAX_SNAP:
			global_position.y += shift
		return

# Nama fungsi ini otomatis dibuat oleh Godot setelah Anda connect sinyal
func _on_area_2d_body_entered(body: Node2D) -> void:
	if body.is_in_group("player") and can_damage:
		if body.has_method("take_damage"):
			body.take_damage(damage_amount, global_position)
			start_damage_cooldown()

func start_damage_cooldown() -> void:
	can_damage = false
	await get_tree().create_timer(0.6).timeout
	can_damage = true
	for body in $Area2D.get_overlapping_bodies():
		if body.is_in_group("player"):
			_on_area_2d_body_entered(body)
