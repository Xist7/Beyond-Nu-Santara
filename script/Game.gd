extends Node2D

@onready var upgrade_menu: Control = $UI/UpgradeMenu
var current_level = 1
var reward_upgrade: Node2D
const STAGE_MUSIC = preload("res://asset/music/suara in game/railgun_rain_nusantara.ogg")
const BOSS_INTRO = preload("res://asset/music/boss battle/BossIntro(masuk stage 5).wav")
const BOSS_LOOP = preload("res://asset/music/boss battle/BossMain(main loop).wav")

@onready var bgm: AudioStreamPlayer = $BGM
const TOUCH_SFX = preload("res://asset/music/menu/Touch Menu.wav")
const BACK_SFX = preload("res://asset/music/menu/Back Touch menu.wav")
var click_sfx: AudioStreamPlayer
const WIN_JINGLE = preload("res://asset/music/boss battle/Win Jingled(win).wav")
const GAMEOVER_SFX = preload("res://asset/music/death/GAMEOVER(menu death).wav")
var gameover_player: AudioStreamPlayer

const MenuStyle = preload("res://script/MenuStyle.gd")
const STAGE_BANNER_SCRIPT = preload("res://script/StageBanner.gd")
var stage_banner: CanvasLayer
const PAUSE_MENU_SCRIPT = preload("res://script/PauseMenu.gd")
const MOVING_CLOUDS_SCRIPT = preload("res://script/MovingClouds.gd")
const STORY_SCRIPT = preload("res://script/Story.gd")
const BOSS_BAR_SCRIPT = preload("res://script/BossBar.gd")
var boss_bar: CanvasLayer
# boss tiap level: [path, nama di bar, variabel HP, variabel HP maksimum]
const BOSSES = {
	2: ["Level2/Boss1", "GOLEM", "current_HP", "Max_HP_boss"],
	4: ["Level4/DragonBoss", "NAGA", "current_HP", "Max_HP"],
	5: ["Level5/AlifBoss", "ALIF MAGOTO", "current_HP", "Max_HP"],
}
var story: Node

func _ready():
	stage_banner = CanvasLayer.new()
	stage_banner.set_script(STAGE_BANNER_SCRIPT)
	add_child(stage_banner)

	# bar darah boss di atas layar
	boss_bar = CanvasLayer.new()
	boss_bar.set_script(BOSS_BAR_SCRIPT)
	add_child(boss_bar)

	# alur cerita & dialog (harus ada sebelum level pertama ditampilkan)
	story = Node.new()
	story.set_script(STORY_SCRIPT)
	story.setup(self, $Player)
	add_child(story)

	# Restart dari pause menu: mulai lagi di level yang sama
	var start_level = Settings.restart_level
	Settings.restart_level = 1
	if start_level > 1:
		change_level(start_level, $Player)
	else:
		show_level(1)
	$UI/DeathMenu.visible = false
	MenuStyle.skin($UI/DeathMenu/VBoxContainer/Button, "RespawnButton.png")
	MenuStyle.skin($UI/DeathMenu/VBoxContainer/Button2, "MainMenuButton.png")
	$UI/DeathMenu/VBoxContainer.add_theme_constant_override("separation", 8)
	# tampilan sama seperti pause menu: game tetap kelihatan di belakang
	$UI/DeathMenu/ColorRect.color = Color(0, 0, 0, 0.6)
	$UI/DeathMenu/VBoxContainer/Label.add_theme_font_size_override("font_size", 28)
	$UI.visible = true
	
	upgrade_menu.process_mode = Node.PROCESS_MODE_ALWAYS
	# musik selalu lewat bus Music (jangan sampai hilang kalau scene disimpan ulang)
	bgm.bus = &"Music"

	# suara klik tombol, tetap bunyi walau game di-pause
	click_sfx = AudioStreamPlayer.new()
	click_sfx.bus = &"SFX"
	click_sfx.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(click_sfx)
	upgrade_menu.upgrade_selected.connect(_on_upgrade_selected)

	# HP bar boss: sesuaikan dengan area merah gambar HP_Front
	for path in ["Level2/Boss1/Boss1HP", "Level4/DragonBoss/Boss2HP", "Level5/AlifBoss/Boss3HP"]:
		if has_node(path):
			fit_hp_bar(get_node(path))

	# bar HP player tersembunyi, muncul saat kena damage
	auto_hide_bar($Player/PlayerHP)
	# bar HP boss di atas kepala tidak dipakai lagi (diganti bar di atas layar)
	for path in ["Level2/Boss1/Boss1HP", "Level4/DragonBoss/Boss2HP", "Level5/AlifBoss/Boss3HP"]:
		if has_node(path):
			var b: CanvasItem = get_node(path)
			b.visible = false
			b.modulate.a = 0.0   # tetap tak terlihat walau ada yang menyalakannya lagi
			b.visibility_changed.connect(func(): if b.visible: b.hide())

	# nama karakter di atas kepala (nama dari GDD)
	add_name_tag($Player, "NAVARA UCUP", Vector2(0, -34))
	if has_node("Level2/Boss1"):
		add_name_tag($Level2/Boss1, "GOLEM", $Level2/Boss1/CollisionShape2D.position + Vector2(0, -33))
	if has_node("Level4/DragonBoss"):
		add_name_tag($Level4/DragonBoss, "NAGA", Vector2(57, -40))
	if has_node("Level5/AlifBoss"):
		add_name_tag($Level5/AlifBoss, "ALIF MAGOTO", Vector2(7, -70))

	# stage 3: awan bergerak + slime
	if has_node("Level3/TileLayer"):
		var clouds := Node2D.new()
		clouds.name = "MovingClouds"
		clouds.set_script(MOVING_CLOUDS_SCRIPT)
		$Level3.add_child(clouds)
		clouds.setup($Level3/TileLayer)

	# menu pause (Esc)
	var pause_menu := Control.new()
	pause_menu.set_script(PAUSE_MENU_SCRIPT)
	$UI.add_child(pause_menu)

func show_level(level):
	current_level = level
	for i in range(1, 6):
		var lvl = get_node("Level" + str(i))
		var aktif = (i == level)

		lvl.visible = aktif
		lvl.process_mode = Node.PROCESS_MODE_INHERIT if aktif else Node.PROCESS_MODE_DISABLED
		lvl.get_node("TileLayer").set_deferred("collision_enabled", aktif)

		if lvl.has_node("ParallaxBackground"):
			lvl.get_node("ParallaxBackground").visible = aktif

		if aktif:
			_set_void_limit(lvl)
	play_level_music(level)
	# bar darah boss level ini (kalau ada)
	if boss_bar:
		var info = BOSSES.get(level)
		if info and has_node(info[0]):
			boss_bar.set_boss(get_node(info[0]), info[1], info[2], info[3])
		else:
			boss_bar.clear()

	# dialog pembuka stage; banner "STAGE X" muncul setelah dialognya selesai
	if story:
		story.on_level_start(level)


# batas void = sedikit di bawah block paling bawah di level ini
func _set_void_limit(lvl: Node) -> void:
	var tiles: TileMapLayer = lvl.get_node("TileLayer")
	var rect := tiles.get_used_rect()
	var bottom := tiles.to_global(tiles.map_to_local(Vector2i(0, rect.end.y)))
	$Player.void_y = bottom.y + 100
			
func play_level_music(level: int) -> void:
	if level == 5:
		bgm.stream = BOSS_INTRO
		bgm.play()
		await bgm.finished
		if current_level == 5:
			bgm.stream = BOSS_LOOP
			bgm.play()
	else:
		if bgm.stream == STAGE_MUSIC and bgm.playing:
			return
		bgm.stream = STAGE_MUSIC
		bgm.play()

func change_level(level: int, player: Node2D):
	# sisa peluru boss dari level sebelumnya dihapus
	for p in get_tree().get_nodes_in_group("boss_projectile"):
		p.queue_free()
	show_level(level)
	var spawn = get_node("Level" + str(level) + "/SpawnPoint")
	player.global_position = spawn.global_position
	player.spawn_point = spawn.global_position
	# masuk level baru: darah penuh
	player.CURRENT_HP_PLAYER = player.MAX_HP_PLAYER
	player.hp_bar.value = player.CURRENT_HP_PLAYER

func show_death_menu():
	# kalah melawan Alif Magoto: langsung ke bad ending, bukan menu respawn
	if current_level == 5 and story:
		story.bad_ending()
		return
	$UI/DeathMenu.visible = true
	gameover_player = play_sfx(GAMEOVER_SFX)


# putar suara sekali; aman dipakai walau node pemanggilnya langsung dihapus / game di-pause
func play_sfx(stream: AudioStream, pitch: float = 1.0, volume_db: float = 0.0) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.pitch_scale = pitch
	p.volume_db = volume_db
	p.bus = &"SFX"
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)
	return p

func play_click(stream: AudioStream) -> void:
	click_sfx.stream = stream
	click_sfx.play()

func _on_button_pressed() -> void:
	# respawn: suara game over dihentikan
	if is_instance_valid(gameover_player):
		gameover_player.queue_free()
	play_click(TOUCH_SFX)
	$UI/DeathMenu.visible = false
	$Player.respawn()
	$Player.set_physics_process(true)

func _on_button_2_pressed() -> void:
	play_click(BACK_SFX)
	await click_sfx.finished
	get_tree().change_scene_to_file("res://scene/Main menu.tscn")

func show_upgrade_choices(player: Node2D) -> void:
	print("Showing upgrade choices")

	if story:
		await story.before_upgrade(current_level)
	reward_upgrade = player
	play_sfx(WIN_JINGLE)
	upgrade_menu.show_upgrades(player)

	get_tree().paused = true

func _on_upgrade_selected(upgrade_id: String) -> void:
	if reward_upgrade:
		reward_upgrade.apply_upgrade(upgrade_id)
	upgrade_menu.visible = false
	reward_upgrade = null
	get_tree().paused = false
	if story:
		story.after_upgrade(current_level)


const NAME_FONT = preload("res://asset/fonts/PressStart2P-Regular.ttf")

# label nama kecil di atas karakter, posisi relatif ke node karakter
func add_name_tag(target: Node2D, text: String, offset: Vector2) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", NAME_FONT)
	label.add_theme_font_size_override("font_size", 8)
	label.add_theme_color_override("font_color", Color(1, 1, 1))
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	label.add_theme_constant_override("outline_size", 4)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.z_index = 2
	label.scale = Vector2(0.5, 0.5)
	target.add_child(label)
	# tengahkan label di atas titik offset
	var size := label.get_minimum_size()
	label.position = offset - Vector2(size.x, size.y) * 0.25
	return label


# gambar HP_Front (64 px) cuma berisi merah di px 15-49; sisanya transparan.
# TextureProgressBar mengisi dari ujung gambar, jadi tanpa ini bar terlihat
# kosong padahal HP boss masih ~20%. Rentang nilai digeser supaya
# HP 0 = ujung kiri merah, HP penuh = ujung kanan merah.
const HP_TEX_WIDTH = 64.0
const HP_FILL_LEFT = 15.0
const HP_FILL_RIGHT = 49.0

func fit_hp_bar(bar: Range, max_hp: float = -1.0) -> void:
	if max_hp < 0:
		max_hp = bar.max_value
	var fill := HP_FILL_RIGHT - HP_FILL_LEFT
	var current := bar.value
	bar.min_value = -max_hp * HP_FILL_LEFT / fill
	bar.max_value = max_hp * (HP_TEX_WIDTH - HP_FILL_LEFT) / fill
	bar.value = current


# bar disembunyikan; muncul kalau nilainya turun (kena damage), lalu memudar setelah 10 detik
func auto_hide_bar(bar: Range) -> void:
	bar.visible = false
	bar.set_meta("last_value", bar.value)
	bar.value_changed.connect(func(v):
		var last: float = bar.get_meta("last_value")
		bar.set_meta("last_value", v)
		if v >= last:
			return
		if bar.has_meta("fade"):
			var old: Tween = bar.get_meta("fade")
			if old:
				old.kill()
		bar.visible = true
		bar.modulate.a = 1.0
		var tw := bar.create_tween()
		tw.tween_interval(10.0)
		tw.tween_property(bar, "modulate:a", 0.0, 0.4)
		tw.tween_callback(bar.hide)
		bar.set_meta("fade", tw))


# SEMENTARA (testing): tombol 1-5 langsung pindah ke stage itu.
# hanya aktif saat dijalankan dari editor / build debug, tidak ada di hasil export release
func _unhandled_input(event: InputEvent) -> void:
	if not OS.is_debug_build():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var lvl: int = event.keycode - KEY_1 + 1
		if lvl >= 1 and lvl <= 5 and not get_tree().paused and not $Player.is_dead:
			change_level(lvl, $Player)
			$Player.velocity = Vector2.ZERO
