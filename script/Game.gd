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

func _ready():
	stage_banner = CanvasLayer.new()
	stage_banner.set_script(STAGE_BANNER_SCRIPT)
	add_child(stage_banner)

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

	# suara klik tombol, tetap bunyi walau game di-pause
	click_sfx = AudioStreamPlayer.new()
	click_sfx.bus = &"SFX"
	click_sfx.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(click_sfx)
	upgrade_menu.upgrade_selected.connect(_on_upgrade_selected)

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
	if stage_banner:
		stage_banner.show_stage(level)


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
	$UI/DeathMenu.visible = true
	gameover_player = play_sfx(GAMEOVER_SFX)


# putar suara sekali; aman dipakai walau node pemanggilnya langsung dihapus / game di-pause
func play_sfx(stream: AudioStream) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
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
