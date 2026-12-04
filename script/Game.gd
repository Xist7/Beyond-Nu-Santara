extends Node2D

@onready var upgrade_menu: Control = $UI/UpgradeMenu
var current_level = 1
var reward_upgrade: Node2D
const STAGE_MUSIC = preload("res://asset/music/suara in game/railgun_rain_nusantara.ogg")
const BOSS_INTRO = preload("res://asset/music/boss battle/BossIntro(masuk stage 5).wav")
const BOSS_LOOP = preload("res://asset/music/boss battle/BossMain(main loop).wav")

@onready var bgm: AudioStreamPlayer = $BGM

func _ready():
	show_level(1)
	$UI/DeathMenu.visible = false
	$UI.visible = true
	
	upgrade_menu.process_mode = Node.PROCESS_MODE_ALWAYS
	upgrade_menu.upgrade_selected.connect(_on_upgrade_selected)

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
	play_level_music(level)
			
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
	show_level(level)
	var spawn = get_node("Level" + str(level) + "/SpawnPoint")
	player.global_position = spawn.global_position
	player.spawn_point = spawn.global_position
	player.last_floor_y = spawn.global_position.y

func show_death_menu():
	$UI/DeathMenu.visible = true

func _on_button_pressed() -> void:
	$UI/DeathMenu.visible = false
	$Player.respawn()
	$Player.set_physics_process(true)

func _on_button_2_pressed() -> void:
	get_tree().change_scene_to_file("res://scene/Main menu.tscn")

func show_upgrade_choices(player: Node2D) -> void:
	print("Showing upgrade choices")

	reward_upgrade = player
	upgrade_menu.show_upgrades(player)

	get_tree().paused = true

func _on_upgrade_selected(upgrade_id: String) -> void:
	if reward_upgrade:
		reward_upgrade.apply_upgrade(upgrade_id)
	upgrade_menu.visible = false
	reward_upgrade = null
	get_tree().paused = false
