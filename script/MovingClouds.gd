extends Node2D

# Stage 3: awan kecil bawaan (yang bikin sempit) dihapus, diganti sedikit awan lebar
# yang bergerak dari ujung kiri ke ujung kanan, satu awan per "lantai".
# Beberapa slime ditaruh di platform lebar yang diam.
# Dipasang dari Game.gd sebagai anak Level3, jadi ikut nonaktif saat level lain dimainkan.

const SLIME_SCENE = preload("res://scene/Slime.tscn")

@export var max_cloud_size := 12     # gumpalan sebesar ini atau lebih kecil dihapus
@export var band_gap := 5            # jarak antar awan bergerak (tile); lompatan player ~4-6 tile
@export var cloud_width := 4         # lebar awan bergerak (tile)
@export var min_span := 10           # awan hanya dibuat kalau ruang kosong selebar ini (tile)
@export var cloud_speed := 55.0      # kecepatan awan (px/detik)
@export var slime_count := 4
@export var ledge_width := 3          # pijakan diam di ujung kiri & kanan tiap lantai awan
@export var cloud_slime_every := 3   # tiap awan bergerak ke-3 ada slime yang ikut menumpang

var tiles: TileMapLayer


func setup(tile_layer: TileMapLayer) -> void:
	tiles = tile_layer
	var groups := _find_groups()
	var cloud_tile := {}   # contoh tile awan untuk awan baru
	var static_groups: Array = []
	for g in groups:
		if g.size() <= max_cloud_size:
			if cloud_tile.is_empty():
				var c: Vector2i = g[0]
				cloud_tile = {"src": tiles.get_cell_source_id(c), "atlas": tiles.get_cell_atlas_coords(c)}
			for c in g:
				tiles.erase_cell(c)
		else:
			static_groups.append(g)
	if not cloud_tile.is_empty():
		_build_moving_clouds(cloud_tile)
	_place_slimes(static_groups)


func _build_moving_clouds(cloud_tile: Dictionary) -> void:
	var used := tiles.get_used_rect()
	var filled := {}
	for c in tiles.get_used_cells():
		filled[c] = true
	var top_row := used.position.y + 3          # di bawah lantai portal
	var start_row := _ground_top(filled) - band_gap
	var side := 0
	var band := 0
	var zig := 0
	var row := start_row
	while row > top_row:
		# kalau di sekitar baris ini sudah ada pijakan diam, tidak perlu awan
		if _has_surface_near(filled, row):
			row -= band_gap
			continue
		var span := _longest_free_span(filled, row, used)
		if span.y - span.x + 1 >= min_span:
			# pola lantai: tiap lantai ke-4 punya pijakan di kiri & kanan (bebas pilih jalur),
			# lantai lain cuma 1 pijakan, bergantian kanan-kiri -> jalur zig-zag
			var both := band % 4 == 0
			var put_left := both or zig % 2 == 1
			var put_right := both or zig % 2 == 0
			if not both:
				zig += 1
			band += 1
			var inner := span
			if put_left:
				for i in ledge_width:
					tiles.set_cell(Vector2i(span.x + i, row), cloud_tile.src, cloud_tile.atlas)
				inner.x = span.x + ledge_width + 1
			if put_right:
				for i in ledge_width:
					tiles.set_cell(Vector2i(span.y - i, row), cloud_tile.src, cloud_tile.atlas)
				inner.y = span.y - ledge_width - 1
			# awan bergerak bolak-balik di sisa ruang
			if inner.y - inner.x + 1 >= cloud_width + 2:
				_make_cloud(cloud_tile, row, inner, side)
			side += 1
		row -= band_gap


# baris paling atas lantai bawah (tempat spawn)
func _ground_top(filled: Dictionary) -> int:
	var spawn := tiles.local_to_map(tiles.to_local(get_parent().get_node("SpawnPoint").global_position))
	var r := spawn.y
	while r < spawn.y + 40 and not filled.has(Vector2i(spawn.x, r)):
		r += 1
	return r


func _has_surface_near(filled: Dictionary, row: int) -> bool:
	for c in filled.keys():
		if abs(c.y - row) <= 2 and not filled.has(c + Vector2i.UP):
			var w := 0
			while filled.has(c + Vector2i(w, 0)) and not filled.has(c + Vector2i(w, -1)):
				w += 1
			if w >= 3:
				return true
	return false


# ruang kosong terpanjang di baris ini (baris atas-bawahnya juga harus kosong)
func _longest_free_span(filled: Dictionary, row: int, used: Rect2i) -> Vector2i:
	var best := Vector2i(0, -1)
	var run_start := -1
	for x in range(used.position.x, used.end.x + 1):
		var free := x < used.end.x
		if free:
			for dy in range(-3, 2):
				if filled.has(Vector2i(x, row + dy)):
					free = false
					break
		if free and run_start < 0:
			run_start = x
		elif not free and run_start >= 0:
			if x - 1 - run_start > best.y - best.x:
				best = Vector2i(run_start, x - 1)
			run_start = -1
	return best


func _make_cloud(cloud_tile: Dictionary, row: int, span: Vector2i, side: int) -> void:
	var src := tiles.tile_set.get_source(cloud_tile.src) as TileSetAtlasSource
	var data := src.get_tile_data(cloud_tile.atlas, 0)
	var body := AnimatableBody2D.new()
	body.sync_to_physics = true
	add_child(body)
	body.global_position = tiles.global_position
	for i in cloud_width:
		var pos := tiles.map_to_local(Vector2i(i, row))
		var tex := AtlasTexture.new()
		tex.atlas = src.texture
		tex.region = src.get_tile_texture_region(cloud_tile.atlas)
		var spr := Sprite2D.new()
		spr.texture = tex
		spr.position = pos
		body.add_child(spr)
		for k in data.get_collision_polygons_count(0):
			var poly := CollisionPolygon2D.new()
			poly.polygon = data.get_collision_polygon_points(0, k)
			poly.position = pos
			body.add_child(poly)

	# bolak-balik dari ujung kiri ke ujung kanan ruang kosong
	var ts := float(tiles.tile_set.tile_size.x)
	var left_x := body.position.x + span.x * ts
	var right_x := body.position.x + (span.y - cloud_width + 1) * ts
	var t := (right_x - left_x) / cloud_speed
	var a := left_x if side % 2 == 0 else right_x
	var b := right_x if side % 2 == 0 else left_x
	body.position.x = a
	var tw := body.create_tween().set_loops().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tw.tween_property(body, "position:x", b, t).from(a).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_interval(0.4)
	tw.tween_property(body, "position:x", a, t).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_interval(0.4)

	# slime menumpang di atas awan (ikut terbawa karena berdiri di AnimatableBody2D)
	if side % cloud_slime_every == 1:
		var slime := SLIME_SCENE.instantiate()
		var top: Vector2 = get_parent().to_global(Vector2(a, 0) + tiles.map_to_local(Vector2i(cloud_width / 2, row))) + Vector2(0, -14)
		get_parent().add_child(slime)
		slime.global_position = top


# kelompokkan tile yang bersentuhan (atas/bawah/kiri/kanan)
func _find_groups() -> Array:
	var left := {}
	for c in tiles.get_used_cells():
		left[c] = true
	var groups: Array = []
	for start in left.keys():
		if not left.has(start):
			continue
		var group: Array = []
		var stack: Array = [start]
		left.erase(start)
		while not stack.is_empty():
			var c: Vector2i = stack.pop_back()
			group.append(c)
			for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				if left.has(c + d):
					left.erase(c + d)
					stack.append(c + d)
		groups.append(group)
	return groups


# slime di permukaan lebar (>= 5 tile) dari gumpalan yang diam, tersebar dari bawah ke atas
func _place_slimes(groups: Array) -> void:
	var surfaces: Array = []
	for g in groups:
		var filled := {}
		for c in g:
			filled[c] = true
		for c in g:
			# awal permukaan: tile tanpa tile di atasnya, dan tile kirinya bukan permukaan
			if filled.has(c + Vector2i.UP):
				continue
			var lc: Vector2i = c + Vector2i.LEFT
			if filled.has(lc) and not filled.has(lc + Vector2i.UP):
				continue
			var w := 0
			while filled.has(c + Vector2i(w, 0)) and not filled.has(c + Vector2i(w, -1)):
				w += 1
			if w >= 5:
				surfaces.append({"cell": c, "w": w})
	# lantai awal (dekat spawn) tidak usah ada slime
	surfaces = surfaces.filter(func(s): return s.cell.y < -2)
	surfaces.sort_custom(func(a, b): return a.cell.y > b.cell.y)
	if surfaces.is_empty():
		return
	var step := maxf(1.0, float(surfaces.size()) / slime_count)
	var i := 0.0
	var placed := 0
	while int(i) < surfaces.size() and placed < slime_count:
		var s = surfaces[int(i)]
		var mid: Vector2i = s.cell + Vector2i(s.w / 2, 0)
		var slime := SLIME_SCENE.instantiate()
		slime.position = tiles.position + tiles.map_to_local(mid) + Vector2(0, -14)
		get_parent().add_child(slime)
		placed += 1
		i += step
