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
var is_animating: bool = false

func _ready() -> void:
	visible = false

	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	$CenterContainer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var cards = [
		$CenterContainer/HBoxContainer/Upgrade1,
		$CenterContainer/HBoxContainer/Upgrade2,
		$CenterContainer/HBoxContainer/Upgrade3
	]
	for i in range(3):
		cards[i].scale = Vector2.ONE
		cards[i].modulate.a = 1.0
		cards[i].pivot_offset = cards[i].custom_minimum_size / 2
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

func _position_cards() -> void:
	var screen_size = get_viewport_rect().size
	var player_pos = target_player.get_global_transform_with_canvas().origin

	var card_size = Vector2(150, 271)
	var row_width = card_size.x * 3 + 8
	var gap = 40.0

	var offset_x = player_pos.x - screen_size.x / 2
	var offset_y = player_pos.y + gap + card_size.y / 2 - screen_size.y / 2

	var max_x = (screen_size.x - row_width) / 2
	var max_y = (screen_size.y - card_size.y) / 2
	offset_x = clamp(offset_x, -max_x, max_x)
	offset_y = clamp(offset_y, -max_y, max_y)

	$CenterContainer.offset_left = offset_x
	$CenterContainer.offset_top = offset_y
	$CenterContainer.offset_right = offset_x
	$CenterContainer.offset_bottom = offset_y

func select_upgrade(index: int) -> void:
	if is_animating:
		return
	is_animating = true
	var upgrade = selected_upgrades[index]
	_clear_effect()
	await _play_orb_animation(index, upgrade["id"])
	_apply_effect(upgrade["id"])
	is_animating = false
	upgrade_selected.emit(upgrade["id"])

func _get_player_sprite() -> AnimatedSprite2D:
	if target_player == null:
		return null
	return target_player.get_node("AnimatedSprite2D")

# hover: karakter berkedip warna atribut
func _preview_effect(index: int) -> void:
	if is_animating:
		return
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

	# kartu berubah jadi bulatan cahaya lalu masuk ke tubuh karakter
func _play_orb_animation(index: int, upgrade_id: String) -> void:
	var cards_node = $CenterContainer/HBoxContainer
	var card: Button = cards_node.get_child(index)
	var color = UPGRADE_COLORS.get(upgrade_id, Color.WHITE)

	# kartu lain memudar
	for c in cards_node.get_children():
		if c != card:
			create_tween().tween_property(c, "modulate:a", 0.0, 0.2)

	# bikin bulatan bercahaya
	var orb = Panel.new()
	var style = StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(999) 
	style.shadow_color = color
	style.shadow_size = 12             
	orb.add_theme_stylebox_override("panel", style)
	orb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	orb.size = Vector2(40, 40)
	orb.pivot_offset = orb.size / 2
	orb.scale = Vector2.ZERO
	add_child(orb)

	# mulai dari tengah kartu
	orb.global_position = card.global_position + card.size / 2 - orb.size / 2

	# tujuan: tengah badan karakter di layar
	var target = target_player.get_global_transform_with_canvas() * target_player.BODY_CENTER

	var tw = create_tween()
	# 1. kartu mengecil, bulatan muncul
	tw.tween_property(card, "scale", Vector2.ZERO, 0.25)
	tw.parallel().tween_property(orb, "scale", Vector2.ONE, 0.25)
	# 2. bulatan terbang ke karakter, makin lama makin cepat
	tw.tween_property(orb, "global_position", target - orb.size / 2, 0.45) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	# 3. terserap ke tubuh
	tw.tween_property(orb, "scale", Vector2.ZERO, 0.15)

	await tw.finished
	orb.queue_free()
