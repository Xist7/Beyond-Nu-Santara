extends Node

# Alur cerita semua stage: tutorial stage 1, dialog pembuka tiap stage,
# dialog setelah boss kalah, dan pertemuan dengan Alif Magoto di stage 5.
# Banner "STAGE X" baru muncul setelah dialog pembuka selesai.

const DIALOG_SCRIPT = preload("res://script/DialogBox.gd")
const FONT = preload("res://asset/fonts/PressStart2P-Regular.ttf")
const SLIME_SCENE = preload("res://scene/Slime.tscn")
const NAVARA_SHEET = preload("res://asset/sprites/Navara Ucup idle.png")
const ALIF_FACE = preload("res://asset/sprites/alif_face.png")
const MAGOTO_FACE = preload("res://asset/sprites/alif_magoto_face.png")
const WIN_SCENE = preload("res://asset/ending/win_scene.jpg")
const LOSE_SCENE = preload("res://asset/ending/lose_scene.jpg")
const WIN_JINGLE = preload("res://asset/music/boss battle/Win Jingled(win).wav")
# musik ending dari Wafi (stage 5): menang = lagu panjang, kalah = lagu pendek
const WIN_MUSIC = preload("res://asset/music/boss battle/creed_of_course(win stage 5).wav")
const LOSE_MUSIC = preload("res://asset/music/boss battle/defeat stage 5.ogg")
const GAMEOVER_SFX = preload("res://asset/music/death/GAMEOVER(menu death).wav")
const NAME_COLOR = Color8(255, 214, 102)
const TEXT_COLOR = Color8(236, 233, 245)

# jeda sebelum dialog pembuka (menunggu animasi keluar portal selesai)
const PORTAL_DELAY = 1.4

var game: Node
var player: CharacterBody2D
var dialog: CanvasLayer
var speakers := {}
# pemandu: "voice" (???) sampai Alif memperkenalkan diri, lalu "alif"
var guide := "alif"
# tombol yang boleh dipakai player di luar dialog: [jalan, loncat, tembak]
var perm := [true, true, true]

# tutorial
var ui: CanvasLayer
var objective: Label
var skip_button: Button
var tutorial_running := false
var skipped := false
var tutorial_slime: Node2D
var hidden_hazards: Array[Node] = []


func setup(g: Node, p: CharacterBody2D) -> void:
	game = g
	player = p


func _ready() -> void:
	var navara_face := AtlasTexture.new()
	navara_face.atlas = NAVARA_SHEET
	navara_face.region = Rect2(76, 44, 100, 100)
	speakers = {
		"nu": {"name": "NAVARA UCUP", "face": navara_face},
		"voice": {"name": "???", "face": ALIF_FACE, "silhouette": true},
		"alif": {"name": "ALIF", "face": ALIF_FACE},
		"magoto": {"name": "ALIF MAGOTO", "face": MAGOTO_FACE},
		"narrator": {"name": "NARATOR", "face": null},
	}
	dialog = CanvasLayer.new()
	dialog.set_script(DIALOG_SCRIPT)
	add_child(dialog)
	_build_tutorial_ui()


# ================================================================ dipanggil Game.gd

func on_level_start(level: int) -> void:
	match level:
		1:
			_stage1()
		2:
			_stage_intro(2, [
				["nu", "Woah?! Tadi itu apa? Aku tiba-tiba pindah tempat!"],
				["guide", "Itu portal. Sekarang kamu ada di Pantai Bimu."],
				["guide", "Mulai dari sini kamu harus serius. Ada monster besar di atas sana!"],
				["guide", "Kalahkan monster itu supaya portalnya terbuka."],
				["nu", "Monster besar...? Oke, aku siap!"],
			])
		3:
			_stage_intro(3, [
				["guide", "Kerja bagus! Semangat, sedikit lagi kamu sampai di Santara."],
				["guide", "Hati-hati, awan di sini bergerak. Perhatikan pijakanmu!"],
				["nu", "Santara sudah lama dikuasai HEADLANGER... Apa masih ada pejuang ASTARAGA yang bertahan di sana?"],
				["guide", "Mungkin saja. Kalau HEADLANGER dikalahkan, mereka pasti bangkit lagi."],
			])
		4:
			_stage_intro(4, [
				["nu", "Woah... ini luar angkasa?! Jadi ini Santara?"],
				["guide", "Ya! Kamu sudah masuk Santara. Aku ditahan tidak jauh dari sini."],
				["guide", "Tapi awas, ada naga yang berkeliaran di sini! HEADLANGER memakainya untuk menjaga jalan ke Santara."],
				["guide", "Hati-hati dengan laser-nya!"],
				["nu", "Naga?! ...Baiklah, tunggu aku, Alif!"],
			])
		5:
			_stage5()


# boss kalah, sebelum memilih kartu upgrade
func before_upgrade(level: int) -> void:
	if level == 2:
		await talk([
			["guide", "Selamat! Kamu hebat, golem itu berhasil kamu kalahkan."],
			["guide", "Oh iya, golem itu meninggalkan hadiah untukmu... sebuah blessing!"],
			["guide", "Pilih satu kartu yang kamu suka."],
		], false)


# setelah memilih kartu upgrade
func after_upgrade(level: int) -> void:
	if level == 4:
		await talk([
			["nu", "Hore! Aku berhasil mengalahkan naga itu!"],
			["nu", "Apakah petualanganku sudah tamat? Alif, kamu di mana?"],
			["nu", "...Eh, suara Alif kok nggak kedengaran dari tadi ya?"],
			["nu", "Mungkin dia ada di balik portal itu. Ayo lanjut!"],
		], false)


# ================================================================ ending

var ending_started := false

# Alif Magoto kalah -> good ending
func final_boss_defeated() -> void:
	if ending_started:
		return
	ending_started = true
	_apply_controls(false, false, false)
	await _wait(1.0)
	await _play_ending(WIN_SCENE, WIN_MUSIC, [
		["narrator", "Serangan terakhir Nu menghantam Alif Magoto. Tubuh sang kapten terpental dan jatuh ke tanah."],
		["narrator", "Armor serta senjatanya hancur, menandakan berakhirnya kekuasaan HEADLANGER di Planet Santara."],
		["narrator", "Setelah perjalanan panjang dari dasar laut Planet Bimu hingga kembali ke tanah kelahirannya..."],
		["narrator", "...Nu akhirnya berhasil menghadapi musuh yang dahulu menghancurkan kehidupannya."],
		["magoto", "Tidak mungkin... Bagaimana bisa seorang prajurit yang dulu hampir mati di medan perang mengalahkanku?!"],
		["nu", "Aku mungkin pernah kalah. Aku mungkin pernah kehilangan segalanya."],
		["nu", "Tapi selama Santara masih memiliki harapan, aku tidak akan pernah menyerah!"],
		["narrator", "Cahaya besar menyelimuti arena, kemudian perlahan menghilang bersama kekuatan HEADLANGER."],
		["narrator", "Kekalahan Alif Magoto menjadi awal runtuhnya kekuasaan HEADLANGER. Bendera ASTARAGA yang dahulu jatuh kini kembali berkibar."],
		["narrator", "Para pejuang yang tersisa mulai berkumpul, sementara penduduk Santara perlahan membangun kembali rumah mereka."],
		["nu", "Perjuangan kita belum selesai untuk seluruh galaksi. Tapi hari ini... Santara telah kembali menjadi rumah kita."],
		["narrator", "Seorang pejuang yang dahulu terjatuh kini menjadi simbol kebangkitan bangsanya."],
		["narrator", "Kekuatan sejati bukan hanya berasal dari energi, melainkan dari keberanian untuk terus berdiri demi sesuatu yang ia cintai."],
		["narrator", "Dan sejak hari itu, nama Navara Ucup dikenang sebagai sosok yang membawa kembali harapan bagi Planet Santara."],
	], "GOOD ENDING", "The Rise of Santara",
	"Terima kasih telah menjadi bagian dari perjalanan Nu. Berkat keberanian dan perjuanganmu, Planet Santara akhirnya mendapatkan kembali kebebasannya. Namun, di balik luasnya galaksi Kodiga, masih banyak misteri dan ancaman yang menanti.")


# HP Nu habis melawan Alif Magoto -> bad ending
func bad_ending() -> void:
	if ending_started:
		return
	ending_started = true
	_apply_controls(false, false, false)
	_freeze(game.get_node("Level5"), true)
	await talk([
		["magoto", "Hah... cuma segini? Ternyata kamu bukan lawan yang sepadan."],
		["magoto", "Aku terlalu mendewakanmu, Navara Ucup."],
	], false)
	await _play_ending(LOSE_SCENE, LOSE_MUSIC, [
		["narrator", "Suara ledakan terdengar di seluruh penjuru Planet Santara. Tubuh Nu terhempas setelah menerima serangan terakhir dari Alif Magoto."],
		["narrator", "Setelah perjalanan panjang melewati berbagai rintangan, Nu akhirnya kembali menginjakkan kaki di tanah kelahirannya."],
		["narrator", "Namun, perjuangan yang telah ia lalui ternyata belum cukup untuk mengubah takdir Santara."],
		["magoto", "Hah... Jadi, inikah pejuang yang selama ini berusaha merebut kembali Santara?"],
		["magoto", "Kau telah berjalan begitu jauh hanya untuk berakhir seperti ini."],
		["magoto", "Santara sekarang adalah milikku. Tidak akan ada lagi ASTARAGA, tidak akan ada lagi perlawanan."],
		["magoto", "Planet ini akan tunduk di bawah kekuasaan HEADLANGER!"],
		["narrator", "Harapan terakhir Santara telah gugur. Pasukan HEADLANGER berhasil mempertahankan kekuasaannya..."],
		["narrator", "...sementara sisa-sisa pejuang ASTARAGA kehilangan sosok yang menjadi harapan mereka."],
		["narrator", "Perjalanan Nu berakhir di tanah kelahirannya sendiri. Dan kali ini... tidak ada lagi kesempatan untuk bangkit."],
	], "BAD ENDING", "The Fall of Santara",
	"Terima kasih telah menemani perjalanan Nu hingga akhir. Meskipun perjuangannya berakhir dengan kekalahan, kisahnya akan selalu menjadi pengingat bahwa harapan harus diperjuangkan, bahkan ketika peluang kemenangan semakin kecil.")


# cutscene: gambar layar penuh (zoom pelan) + narasi, judul ending, narasi penutup, tombol ke menu
func _play_ending(image: Texture2D, sfx: AudioStream, lines: Array, title: String, subtitle: String, closing: String) -> void:
	game.bgm.stop()
	game.get_node("UI").visible = false
	if game.boss_bar:
		game.boss_bar.clear()

	var layer := CanvasLayer.new()
	layer.layer = 25   # di bawah kotak dialog (30)
	add_child(layer)
	var black := ColorRect.new()
	black.color = Color(0, 0, 0, 0)
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(black)

	var pic := TextureRect.new()
	pic.texture = image
	pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.modulate.a = 0.0
	layer.add_child(pic)

	var tw := create_tween()
	tw.tween_property(black, "color:a", 1.0, 1.0)
	tw.tween_property(pic, "modulate:a", 1.0, 1.2)
	await tw.finished
	_play_ending_music(sfx)
	# zoom pelan selama narasi
	pic.pivot_offset = pic.size / 2
	pic.create_tween().tween_property(pic, "scale", Vector2.ONE * 1.1, 60.0).set_trans(Tween.TRANS_SINE)

	var resolved := []
	for line in lines:
		resolved.append([speakers[line[0]], line[1]])
	await dialog.say(resolved)

	# judul ending
	var fade := create_tween()
	fade.tween_property(pic, "modulate:a", 0.25, 1.2)
	await fade.finished
	var title_label := _ending_label(title, 48, NAME_COLOR, -60)
	var sub_label := _ending_label(subtitle, 20, TEXT_COLOR, 10)
	layer.add_child(title_label)
	layer.add_child(sub_label)
	var t2 := create_tween()
	t2.tween_property(title_label, "modulate:a", 1.0, 1.0)
	t2.tween_property(sub_label, "modulate:a", 1.0, 0.8)
	t2.tween_interval(3.0)
	t2.tween_property(title_label, "modulate:a", 0.0, 0.8)
	t2.parallel().tween_property(sub_label, "modulate:a", 0.0, 0.8)
	await t2.finished

	# narasi penutup (terima kasih), lalu credit bergulir ke atas, tombol kembali di paling bawah
	var vp_size := get_viewport().get_visible_rect().size
	var roll := VBoxContainer.new()
	roll.add_theme_constant_override("separation", 10)
	roll.size = Vector2(vp_size.x, 0)
	roll.modulate.a = 0.0
	layer.add_child(roll)

	var close_label := _credit_label(closing, 16, TEXT_COLOR)
	close_label.add_theme_constant_override("line_spacing", 12)
	roll.add_child(close_label)
	_credit_space(roll, vp_size.y * 0.45)   # credit mulai dari bawah layar

	for item in CREDITS:
		match item[0]:
			"title":
				_credit_space(roll, 40)
				roll.add_child(_credit_label(item[1], 28, NAME_COLOR))
				_credit_space(roll, 16)
			"role":
				_credit_space(roll, 14)
				roll.add_child(_credit_label(item[1], 12, NAME_COLOR))
			"name":
				roll.add_child(_credit_label(item[1], 16, TEXT_COLOR))
			"thanks":
				_credit_space(roll, 80)
				roll.add_child(_credit_label(item[1], 24, NAME_COLOR))
	var btn := Button.new()
	btn.text = "KEMBALI KE MENU"
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_override("font", FONT)
	btn.add_theme_font_size_override("font_size", 16)
	btn.add_theme_color_override("font_color", TEXT_COLOR)
	btn.add_theme_color_override("font_hover_color", NAME_COLOR)
	var bsb := StyleBoxFlat.new()
	bsb.bg_color = Color(0.04, 0.03, 0.10, 0.8)
	bsb.border_color = NAME_COLOR
	bsb.set_border_width_all(2)
	bsb.set_corner_radius_all(4)
	bsb.set_content_margin_all(14)
	for st in ["normal", "hover", "pressed"]:
		btn.add_theme_stylebox_override(st, bsb)
	# tombol melayang di bawah layar (bukan bagian dari credit), muncul belakangan
	btn.anchor_left = 0.5
	btn.anchor_right = 0.5
	btn.anchor_top = 1.0
	btn.anchor_bottom = 1.0
	btn.offset_left = -160
	btn.offset_right = 160
	btn.offset_top = -80
	btn.offset_bottom = -30
	btn.modulate.a = 0.0
	btn.visible = false
	btn.pressed.connect(func(): get_tree().change_scene_to_file("res://scene/Main menu.tscn"))

	# bayangan gelap di bawah layar: credit memudar sebelum lewat di belakang tombol
	var shade := TextureRect.new()
	var grad := Gradient.new()
	grad.set_color(0, Color(0, 0, 0, 0))
	grad.set_color(1, Color(0, 0, 0, 1))
	grad.add_point(0.55, Color(0, 0, 0, 0.85))
	var gtex := GradientTexture2D.new()
	gtex.gradient = grad
	gtex.fill_from = Vector2(0, 0)
	gtex.fill_to = Vector2(0, 1)
	gtex.width = 4
	gtex.height = 64
	shade.texture = gtex
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.anchor_top = 1.0
	shade.anchor_bottom = 1.0
	shade.anchor_right = 1.0
	shade.offset_top = -190
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.modulate.a = 0.0
	layer.add_child(shade)
	layer.add_child(btn)

	# tunggu ukuran tersusun, taruh tulisan terima kasih di tengah layar
	await get_tree().process_frame
	roll.size = Vector2(vp_size.x, roll.get_combined_minimum_size().y)
	roll.position = Vector2(0, (vp_size.y - close_label.size.y) / 2)
	create_tween().tween_property(roll, "modulate:a", 1.0, 1.2)
	await _wait(5.0)

	# gulir sampai "Thank you for playing!" berhenti agak di atas tombol
	var end_y := vp_size.y - 230.0 - roll.size.y   # di atas bayangan gelap
	var dist := roll.position.y - end_y
	var scroll := create_tween()
	scroll.tween_property(roll, "position:y", end_y, dist / CREDIT_SPEED)

	# beberapa detik setelah credit mulai jalan, tombol kembali muncul di bawah layar
	await _wait(BUTTON_DELAY)
	btn.visible = true
	var show := create_tween().set_parallel()
	show.tween_property(btn, "modulate:a", 1.0, 0.6)
	show.tween_property(shade, "modulate:a", 1.0, 0.6)


# musik ending (Wafi) lewat bus Music, terus jalan sampai credit selesai
func _play_ending_music(music: AudioStream) -> void:
	game.bgm.stream = music
	game.bgm.bus = &"Music"
	game.bgm.volume_db = 0.0
	game.bgm.play()
	# musik kalah pendek (9 detik): diulang terus selama ending & credit
	if music == LOSE_MUSIC:
		game.bgm.finished.connect(game.bgm.play)


# isi credit (dari atas ke bawah)
const CREDIT_SPEED = 45.0   # px per detik
const BUTTON_DELAY = 4.0    # detik setelah credit mulai bergulir, tombol kembali muncul
const CREDITS = [
	["title", "KODIGA STDio TEAM"],
	["role", "Game Designer"], ["name", "Galih Sigit Satrio"],
	["role", "Artist"], ["name", "Kenzie Sahasika Tariana"],
	["role", "Programmer"], ["name", "Christopher Leon Saputra"],
	["role", "Sound Designer"], ["name", "Wafi Ziqra Maulana"],
	["title", "ASSET CREDITS"],
	["role", "Sprites"],
	["name", "analogStudios_ (itch.io)"], ["name", "Knight, Slime, Platforms, Coin"],
	["role", ""],
	["name", "RottingPixels (itch.io)"], ["name", "World Tileset, Fruit"],
	["role", ""],
	["name", "Ansimuz (ansimuz.com)"], ["name", "Bullet, Stage Background"],
	["role", ""],
	["name", "Luis Zuno (Ansimuz)"], ["name", "Stage Background"],
	["role", ""],
	["name", "CraftPix.net"], ["name", "Stage Background, Upgrade Card Icons"],
	["role", "Font"], ["name", "Pixel Operator"], ["name", "Jayvee Enaguas (HarvettFox96)"],
	["thanks", "Thank you for playing!"],
]


func _credit_label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 8)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(get_viewport().get_visible_rect().size.x - 240, 0)
	l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return l


func _credit_space(parent: Control, h: float) -> void:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	parent.add_child(c)


func _ending_label(text: String, size: int, color: Color, y: float) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 8)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.anchor_right = 1.0
	l.anchor_top = 0.5
	l.anchor_bottom = 0.5
	l.offset_top = y
	l.offset_bottom = y + 40
	l.modulate.a = 0.0
	return l


# ================================================================ alat bantu

# tampilkan dialog. Selama dialog player tidak bisa bergerak dan level dibekukan.
func talk(lines: Array, freeze := true) -> void:
	var resolved := []
	for line in lines:
		var key: String = guide if line[0] == "guide" else line[0]
		resolved.append([speakers[key], line[1]])
	var lvl := _current_level()
	_apply_controls(false, false, false)
	if freeze:
		_freeze(lvl, true)
	await dialog.say(resolved)
	if dialog.aborted:
		return   # dialog di-skip; yang men-skip yang mengatur kontrol
	if freeze:
		_freeze(lvl, false)
	_apply_controls(perm[0], perm[1], perm[2])


func _set_perm(move: bool, jump: bool, shoot: bool) -> void:
	perm = [move, jump, shoot]
	_apply_controls(move, jump, shoot)


func _apply_controls(move: bool, jump: bool, shoot: bool) -> void:
	if is_instance_valid(player):
		player.allow_move = move
		player.allow_jump = jump
		player.allow_shoot = shoot


func _wait(t: float) -> void:
	await get_tree().create_timer(t, false).timeout


func _current_level() -> Node:
	return game.get_node("Level" + str(game.current_level))


# bekukan musuh/jebakan di level (tile, background, portal tetap jalan)
func _freeze(lvl: Node, on: bool) -> void:
	for c in lvl.get_children():
		if c.name in ["TileLayer", "ParallaxBackground", "SpawnPoint"] or "Portal" in String(c.name):
			continue
		if c in hidden_hazards:
			continue
		c.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT


func _stage_intro(level: int, lines: Array) -> void:
	_apply_controls(false, false, false)
	_freeze(game.get_node("Level" + str(level)), true)
	await _wait(PORTAL_DELAY)
	await talk(lines)
	game.stage_banner.show_stage(level)


# ================================================================ stage 1 + tutorial

func _stage1() -> void:
	var lvl: Node = game.get_node("Level1")
	var portal := lvl.get_node_or_null("Portal")
	if portal and portal.has_signal("arrow_shown"):
		portal.arrow_shown.connect(_on_stage1_arrow, CONNECT_ONE_SHOT)

	# dialog & tutorial selalu diputar ulang tiap mulai dari stage 1 (bisa di-skip)

	# tampilan awal harus kelihatan aman: slime & duri disembunyikan dulu
	_hide_hazards(lvl)
	tutorial_running = true
	skipped = false
	guide = "voice"
	_set_perm(false, false, false)
	skip_button.visible = true

	await _wait(1.0)
	if skipped: return
	await talk([
		["voice", "Halo, Navara Ucup! Selamat datang di Bimu."],
		["nu", "Hah?! Suara siapa itu? Kamu siapa?"],
		["voice", "Ah, maaf... aku lupa memperkenalkan diri."],
		["voice", "Namaku Alif. Aku ditahan pasukan HEADLANGER di Santara, dunia di seberang Bimu. Cuma suaraku yang bisa sampai ke sini."],
	])
	if skipped: return
	# sudah memperkenalkan diri: wajah & nama Alif mulai muncul
	guide = "alif"
	await talk([
		["nu", "HEADLANGER?! Santara itu tanah kelahiranku..."],
		["nu", "Aku dulu prajurit ASTARAGA yang melawan mereka, sampai aku kalah dan terdampar di sini."],
		["alif", "Kalau begitu kamu orang yang tepat. Tolong selamatkan aku, Navara Ucup! Aku akan memandumu sampai ke Santara."],
		["nu", "Baiklah. Kali ini aku tidak akan kalah lagi!"],
		["alif", "Terima kasih! Sebelum berangkat, kita latihan dasar dulu. Tekan A ke kiri dan D ke kanan."],
	])
	if skipped: return

	# 1. jalan (hanya A/D yang aktif)
	_set_perm(true, false, false)
	await _objective_until("Tekan  A  dan  D  untuk berjalan", _walked_both_ways)
	if skipped: return
	await talk([
		["alif", "Bagus! Sekarang coba loncat dengan menekan W atau Space."],
		["alif", "Tekan W atau Space sekali lagi saat di udara untuk loncat dua kali."],
	])
	if skipped: return

	# 2. loncat (A/D + W/Space)
	_set_perm(true, true, false)
	await _objective_until("Tekan  W  atau  SPACE  untuk loncat (2x untuk double jump)", _double_jumped)
	if skipped: return

	# 3. slime tiba-tiba muncul di lantai paling bawah
	await _go_down()
	if skipped: return
	tutorial_slime = _spawn_slime()
	await _wait(0.5)
	if skipped: return
	await talk([
		["nu", "Eh?! Ada sesuatu di depan!"],
		["alif", "Itu slime! Klik kiri untuk menembak. Kalahkan dia!"],
	])
	if skipped: return
	_set_perm(true, true, true)
	if is_instance_valid(tutorial_slime):
		tutorial_slime.move_speed = 30.0
		_show_objective(SHOOT_TEXT)
		while is_instance_valid(tutorial_slime) and not skipped:
			# naik ke platform atas: suruh turun dulu
			var text := SHOOT_TEXT if _on_bottom() else DOWN_TEXT
			if objective.text != text:
				_show_objective(text)
			await get_tree().process_frame
		if skipped: return
		objective.visible = false

	await _wait(0.6)
	if skipped: return
	await talk([
		["nu", "Berhasil! Ternyata nggak terlalu susah."],
		["alif", "Hebat! Sekarang naik terus ke atas. Hati-hati, jalannya nggak semulus tadi."],
		["alif", "Selamat berpetualang, Navara Ucup!"],
	])
	if skipped: return
	_finish_tutorial()


func _finish_tutorial() -> void:
	tutorial_running = false
	Settings.tutorial_done = true
	guide = "alif"
	skip_button.visible = false
	objective.visible = false
	_freeze(game.get_node("Level1"), false)
	_reveal_hazards()
	_set_perm(true, true, true)
	game.stage_banner.show_stage(1)


func skip_tutorial() -> void:
	if not tutorial_running or skipped:
		return
	skipped = true
	dialog.abort()
	if is_instance_valid(tutorial_slime):
		tutorial_slime.queue_free()
	_finish_tutorial()


# sampai di baris portal: panah biru muncul, Alif menjelaskan (khusus stage 1)
func _on_stage1_arrow() -> void:
	if tutorial_running:
		return
	await talk([
		["guide", "Lihat panah biru itu? Panah itu menunjuk ke portal."],
		["guide", "Masuk ke portal untuk lanjut ke stage berikutnya!"],
	])


# selama tutorial player tidak boleh naik lebih dari ~10 blok dari lantai bawah
const TUTORIAL_CEILING_BLOCKS = 10
const TILE = 16.0
var alert_cooldown := 0.0

func _physics_process(delta: float) -> void:
	alert_cooldown -= delta
	if not tutorial_running or not is_instance_valid(player):
		return
	var floor_y: float = game.get_node("Level1/SpawnPoint").global_position.y + 10.0
	var limit := floor_y - TUTORIAL_CEILING_BLOCKS * TILE
	if player.global_position.y < limit:
		# atap tak terlihat: player tertahan di batas ini
		player.global_position.y = limit
		player.velocity.y = maxf(player.velocity.y, 60.0)
		if alert_cooldown <= 0.0 and not dialog.is_open():
			alert_cooldown = 6.0
			talk([
				[guide, "Eits! Jangan ke atas dulu, di atas sana bahaya!"],
				[guide, "Selesaikan latihannya dulu. Ayo turun ke bawah."],
			])


func _hide_hazards(lvl: Node) -> void:
	hidden_hazards.clear()
	for c in lvl.get_children():
		var n := String(c.name)
		if n.begins_with("Slime") or n.begins_with("Spike"):
			c.visible = false
			c.process_mode = Node.PROCESS_MODE_DISABLED
			hidden_hazards.append(c)


func _reveal_hazards() -> void:
	for c in hidden_hazards:
		if not is_instance_valid(c):
			continue
		c.process_mode = Node.PROCESS_MODE_INHERIT
		c.visible = true
		c.modulate.a = 0.0
		c.create_tween().tween_property(c, "modulate:a", 1.0, 0.6)
	hidden_hazards.clear()


var _went_left := false
var _went_right := false
func _walked_both_ways() -> bool:
	if Input.is_action_pressed("move_left"):
		_went_left = true
	if Input.is_action_pressed("move_right"):
		_went_right = true
	return _went_left and _went_right


const SHOOT_TEXT = "Klik kiri untuk menembak  -  kalahkan slime!"
const DOWN_TEXT = "Turun dulu ke bawah!"

# player masih di lantai paling bawah (sebaris dengan titik spawn)?
func _on_bottom() -> bool:
	var spawn: Node2D = game.get_node("Level1/SpawnPoint")
	return player.global_position.y > spawn.global_position.y - 30.0


func _go_down() -> void:
	if _on_bottom() and player.is_on_floor():
		return
	_show_objective(DOWN_TEXT)
	while not (_on_bottom() and player.is_on_floor()) and not skipped:
		await get_tree().process_frame
	objective.visible = false
	if not skipped:
		await _wait(0.3)


func _double_jumped() -> bool:
	return player.jump_count >= 2


func _objective_until(text: String, check: Callable) -> void:
	_show_objective(text)
	while not check.call() and not skipped:
		await get_tree().process_frame
	objective.visible = false
	if not skipped:
		await _wait(0.5)


# slime muncul tiba-tiba di depan player (di lantai yang sama) dengan efek pop
func _spawn_slime() -> Node2D:
	var slime: Node2D = SLIME_SCENE.instantiate()
	var dir := -1.0 if player.sprite.flip_h else 1.0
	var x := player.global_position.x + 110 * dir
	if x < 30.0 or x > 500.0:   # mentok tembok: muncul di sisi satunya
		x = player.global_position.x - 110 * dir
	game.get_node("Level1").add_child(slime)
	slime.global_position = _ground_point(x)
	slime.move_speed = 0.0   # diam dulu selama dialog
	# efek pop di sprite saja (body fisika jangan di-scale)
	var spr: Node2D = slime.get_node("AnimatedSprite2D")
	var normal := spr.scale
	spr.scale = Vector2.ZERO
	spr.create_tween().tween_property(spr, "scale", normal, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return slime


func _ground_point(x: float) -> Vector2:
	# selalu dari lantai paling bawah (titik spawn), bukan dari platform atas
	var from := Vector2(x, game.get_node("Level1/SpawnPoint").global_position.y - 20)
	var query := PhysicsRayQueryParameters2D.create(from, from + Vector2(0, 300))
	query.exclude = [player.get_rid()]
	var hit := player.get_world_2d().direct_space_state.intersect_ray(query)
	if hit:
		return hit.position - Vector2(0, 14)   # alas collision slime 12px di bawah origin
	return Vector2(x, from.y)


# ================================================================ stage 5

func _stage5() -> void:
	var alif: Node = game.get_node_or_null("Level5/AlifBoss")
	_apply_controls(false, false, false)
	await _wait(PORTAL_DELAY * 0.5)
	if alif:
		alif.begin_intro()
		_face_towards(alif)
	await _wait(1.0)
	if alif:
		_face_towards(alif)   # Alif sudah di posisinya: Ucup menoleh ke arahnya
	await talk([
		["magoto", "Hahaha... akhirnya kamu sampai juga, Navara Ucup."],
		["nu", "Suara itu...! Kamu Alif? Bukannya kamu ditahan di Santara?"],
		["magoto", "Ditahan? Hahaha! Santara ini wilayahku. Akulah Alif Magoto, kapten HEADLANGER!"],
		["nu", "Kapten HEADLANGER...?! Jadi kamu yang menghancurkan ASTARAGA!"],
		["nu", "Jadi kamu menipuku?! Kenapa kamu melakukan ini?!"],
		["magoto", "Aku bosan. Aku cuma mencari lawan yang sepadan."],
		["magoto", "Dan setelah melihatmu sampai sejauh ini... kamu memang kuat."],
		["magoto", "Ayo, lawan aku, Navara Ucup!"],
	], false)
	game.stage_banner.show_stage(5)
	if alif:
		alif.defeated.connect(final_boss_defeated, CONNECT_ONE_SHOT)
		alif.start_fight()


# Navara Ucup menghadap ke target (selama dialog dia diam, jadi arahnya tetap)
func _face_towards(target: Node2D) -> void:
	var dir := signf(target.global_position.x - player.global_position.x)
	if dir == 0.0:
		return
	player.sprite.flip_h = dir < 0.0
	player.last_direction = dir


# ================================================================ UI tutorial

func _build_tutorial_ui() -> void:
	ui = CanvasLayer.new()
	ui.layer = 31
	add_child(ui)

	objective = Label.new()
	objective.add_theme_font_override("font", FONT)
	objective.add_theme_font_size_override("font_size", 16)
	objective.add_theme_color_override("font_outline_color", Color.BLACK)
	objective.add_theme_constant_override("outline_size", 6)
	objective.anchor_right = 1.0
	objective.offset_top = 70
	objective.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.03, 0.10, 0.7)
	sb.set_content_margin_all(12)
	objective.add_theme_stylebox_override("normal", sb)
	objective.mouse_filter = Control.MOUSE_FILTER_IGNORE
	objective.visible = false
	ui.add_child(objective)

	skip_button = Button.new()
	skip_button.text = "SKIP TUTORIAL [TAB]"
	skip_button.focus_mode = Control.FOCUS_NONE
	skip_button.add_theme_font_override("font", FONT)
	skip_button.add_theme_font_size_override("font_size", 12)
	skip_button.add_theme_color_override("font_color", TEXT_COLOR)
	skip_button.add_theme_color_override("font_hover_color", NAME_COLOR)
	var bsb := StyleBoxFlat.new()
	bsb.bg_color = Color(0.04, 0.03, 0.10, 0.7)
	bsb.border_color = Color(NAME_COLOR, 0.6)
	bsb.set_border_width_all(2)
	bsb.set_corner_radius_all(4)
	bsb.set_content_margin_all(10)
	for st in ["normal", "hover", "pressed"]:
		skip_button.add_theme_stylebox_override(st, bsb)
	skip_button.anchor_left = 1.0
	skip_button.anchor_right = 1.0
	skip_button.offset_left = -280
	skip_button.offset_right = -20
	skip_button.offset_top = 20
	skip_button.offset_bottom = 60
	skip_button.pressed.connect(skip_tutorial)
	skip_button.visible = false
	ui.add_child(skip_button)


func _show_objective(text: String) -> void:
	objective.text = text
	objective.visible = true
	objective.pivot_offset = Vector2(get_viewport().get_visible_rect().size.x / 2, 20)
	objective.scale = Vector2(1, 0)
	objective.create_tween().tween_property(objective, "scale:y", 1.0, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _unhandled_input(event: InputEvent) -> void:
	if tutorial_running and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_TAB:
		get_viewport().set_input_as_handled()
		skip_tutorial()
