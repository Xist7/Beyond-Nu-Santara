extends Node

# autoload: simpan & terapkan pengaturan (volume) ke seluruh game

const SAVE_PATH = "user://settings.cfg"

var music_volume: float = 100.0   # 0 - 100
var sfx_volume: float = 100.0     # 0 - 100

# level tujuan saat tombol Restart ditekan (dibaca Game.gd setelah scene di-reload)
var restart_level: int = 1


func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		music_volume = cfg.get_value("audio", "music", 100.0)
		sfx_volume = cfg.get_value("audio", "sfx", 100.0)
	_apply("Music", music_volume)
	_apply("SFX", sfx_volume)


func set_music_volume(value: float) -> void:
	music_volume = value
	_apply("Music", value)
	_save()


func set_sfx_volume(value: float) -> void:
	sfx_volume = value
	_apply("SFX", value)
	_save()


# 0-100 diubah ke desibel; 0 = bisu total
func _apply(bus_name: String, value: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	AudioServer.set_bus_mute(idx, value <= 0.0)
	AudioServer.set_bus_volume_db(idx, linear_to_db(value / 100.0))


func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("audio", "sfx", sfx_volume)
	cfg.save(SAVE_PATH)
