extends Control


signal upgrade_selected(upgrade_name: String)

var upgrades = [
	{
		"id": "max_hp",
		"name": "Vitality",
		"description": "Max HP +20 dan memulihkan 20 HP",
		"image": "res://asset/UP_Card/cardVital.png"
	},
	{
		"id": "damage",
		"name": "Heavy Bullet",
		"description": "Damage projectile +10",
		"image": "res://asset/UP_Card/cardHeavyBullet.png"
	},
	{
		"id": "attack_speed",
		"name": "Rapid Fire",
		"description": "Cooldown menembak berkurang",
		"image": "res://asset/UP_Card/cardRapidFire.png"
	},
	{
		"id": "movement_speed",
		"name": "Swift Boots",
		"description": "Movement Speed +30",
		"image": "res://asset/UP_Card/cardSwiftBoots.png"
	},
	{
		"id": "heal",
		"name": "Healing",
		"description": "Memulihkan 30 HP",
		"image": "res://asset/UP_Card/cardHealing.png"
	},
	{
		"id" : "jump",
		"name" : "High Jump",
		"description" : "Jump Height +100",
		"image": "res://asset/UP_Card/cardHighJump.png"
	}
]

var selected_upgrades: Array = []
# warna efek tiap atribut, diambil dari aset asset/UP_Card
const UPGRADE_COLORS = {
	"heal": Color("#36936e"), #
	"damage": Color("#d4a83c"),          
	"jump": Color("#9a4eb9"),            
	"attack_speed": Color("#72aad2"),    
	"movement_speed": Color("#d7ed54"),  
	"max_hp": Color("#c8402e")           
}

var target_player: Node2D
var effect_tween: Tween

func _ready() -> void:
	visible = false

	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	$CenterContainer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	$CenterContainer.offset_top = 170
	$CenterContainer.offset_bottom = 170

	var cards = [
		$CenterContainer/HBoxContainer/Upgrade1,
		$CenterContainer/HBoxContainer/Upgrade2,
		$CenterContainer/HBoxContainer/Upgrade3
	]
	for i in range(3):
		cards[i].custom_minimum_size = Vector2(150, 271)
		cards[i].flat = true
		cards[i].pressed.connect(func(): select_upgrade(i))
		cards[i].mouse_entered.connect(func(): _preview_effect(i))
		cards[i].mouse_exited.connect(_clear_effect)

func show_upgrades(player: Node2D) -> void:
	target_player = player
	selected_upgrades = upgrades.duplicate(true)
	selected_upgrades.shuffle()
	selected_upgrades = selected_upgrades.slice(0, 3)

	var cards = [
		$CenterContainer/HBoxContainer/Upgrade1,
		$CenterContainer/HBoxContainer/Upgrade2,
		$CenterContainer/HBoxContainer/Upgrade3
	]

	for i in range(3):
		cards[i].text = ""
		cards[i].icon = load(selected_upgrades[i]["image"])
		cards[i].expand_icon = true

	visible = true

func select_upgrade(index: int) -> void:
	var upgrade = selected_upgrades[index]
	_apply_effect(upgrade["id"])
	upgrade_selected.emit(upgrade["id"])

func _get_player_sprite() -> AnimatedSprite2D:
	if target_player == null:
		return null
	return target_player.get_node("AnimatedSprite2D")

# hover: karakter berkedip warna atribut
func _preview_effect(index: int) -> void:
	var sprite = _get_player_sprite()
	if sprite == null:
		return
	var color = UPGRADE_COLORS.get(selected_upgrades[index]["id"], Color.WHITE)
	if effect_tween:
		effect_tween.kill()
	effect_tween = create_tween().set_loops()
	effect_tween.tween_property(sprite, "modulate", color, 0.4)
	effect_tween.tween_property(sprite, "modulate", Color.WHITE, 0.4)

# keluar hover: kembali normal
func _clear_effect() -> void:
	if effect_tween:
		effect_tween.kill()
	var sprite = _get_player_sprite()
	if sprite:
		sprite.modulate = Color.WHITE

# klik: flash + membesar sebentar, efek "masuk" ke karakter
func _apply_effect(upgrade_id: String) -> void:
	_clear_effect()
	var sprite = _get_player_sprite()
	if sprite == null:
		return
	var color = UPGRADE_COLORS.get(upgrade_id, Color.WHITE)
	var normal_scale = sprite.scale
	sprite.modulate = color * 1.5   # lebih terang dari warna aslinya
	effect_tween = create_tween()
	effect_tween.tween_property(sprite, "scale", normal_scale * 1.3, 0.15)
	effect_tween.tween_property(sprite, "scale", normal_scale, 0.15)
	effect_tween.parallel().tween_property(sprite, "modulate", Color.WHITE, 0.5)