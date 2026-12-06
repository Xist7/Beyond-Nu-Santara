extends Node

# autoload: simpan & terapkan pengaturan (volume) ke seluruh game

const SAVE_PATH = "user://settings.cfg"

var music_volume: float = 100.0   # 0 - 100
var sfx_volume: float = 100.0     # 0 - 100

# tampilan: fullscreen atau jendela dengan ukuran pilihan
const RESOLUTIONS = [Vector2i(1152, 648), Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080)]
var fullscreen: bool = true
var resolution_index: int = 0

# level tujuan saat tombol Restart ditekan (dibaca Game.gd setelah scene di-reload)
var restart_level: int = 1

# tutorial stage 1 cukup sekali per sesi (tidak muncul lagi saat restart)
var tutorial_done: bool = false


func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		music_volume = cfg.get_value("audio", "music", 100.0)
		sfx_volume = cfg.get_value("audio", "sfx", 100.0)
		fullscreen = cfg.get_value("display", "fullscreen", true)
		resolution_index = clampi(cfg.get_value("display", "resolution", 0), 0, RESOLUTIONS.size() - 1)
	_apply("Music", music_volume)
	_apply("SFX", sfx_volume)
	apply_display.call_deferred()


# F11: pindah fullscreen <-> jendela, langsung disimpan
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F11:
		fullscreen = not fullscreen
		apply_display()
		_save()


func save_display(is_fullscreen: bool, res_index: int) -> void:
	fullscreen = is_fullscreen
	resolution_index = res_index
	apply_display()
	_save()


func apply_display() -> void:
	if fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	var size: Vector2i = RESOLUTIONS[resolution_index]
	# jangan lebih besar dari layar monitor
	var screen := DisplayServer.screen_get_usable_rect()
	size = size.min(screen.size)
	DisplayServer.window_set_size(size)
	DisplayServer.window_set_position(screen.position + (screen.size - size) / 2)


# coba volume tanpa menyimpan (dipakai saat slider digeser)
func preview_volume(bus_name: String, value: float) -> void:
	_apply(bus_name, value)


# simpan volume ke file
func save_volumes(music: float, sfx: float) -> void:
	music_volume = music
	sfx_volume = sfx
	_apply("Music", music)
	_apply("SFX", sfx)
	_save()


# batal: kembalikan ke volume yang terakhir disimpan
func revert_volumes() -> void:
	_apply("Music", music_volume)
	_apply("SFX", sfx_volume)


# 0-100 diubah ke desibel; 0 = bisu total.
# dikuadratkan karena telinga mendengar secara logaritmik: tanpa ini volume 1 masih kencang
func _apply(bus_name: String, value: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	AudioServer.set_bus_mute(idx, value <= 0.0)
	AudioServer.set_bus_volume_db(idx, linear_to_db(pow(value / 100.0, 2.0)))


func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("audio", "sfx", sfx_volume)
	cfg.set_value("display", "fullscreen", fullscreen)
	cfg.set_value("display", "resolution", resolution_index)
	cfg.save(SAVE_PATH)
