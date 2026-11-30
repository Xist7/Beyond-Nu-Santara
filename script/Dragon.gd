extends CharacterBody2D

enum BossState {
	Entering,
	Attacking,
	Teleporting,
	Dead
}

@export var player: CharacterBody2D
@export_group("References")
@export var beam_scene: PackedScene
@export var entry_point: Marker2D
@export var combat_point: Marker2D
@export var left_point: Marker2D
@export var right_point: Marker2D

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var charge_sphere: AnimatedSprite2D = $ChargeSphere

@onready var beam_origins: Array[Marker2D] = [
	$BeamOrigin,
	$BeamOrigin2,
	$BeamOrigin3
]

var current_state: BossState = BossState.Entering
var current_beam: Area2D = null
var attacking := false
var attack_interrupted := false
var is_teleporting := false
var teleport_index := 0
