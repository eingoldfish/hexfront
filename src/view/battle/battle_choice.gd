class_name BattleChoice
extends Control
## Before a battle the player is part of: fight it yourself or have it computed
## (concept decision 3). Emits the choice; the caller starts the battle either way.

signal play_chosen
signal compute_chosen

@onready var _title: Label = %ChoiceTitle
@onready var _play_button: Button = %PlayButton
@onready var _compute_button: Button = %ComputeButton


func _ready() -> void:
	visible = false
	_play_button.pressed.connect(func() -> void:
		visible = false
		play_chosen.emit())
	_compute_button.pressed.connect(func() -> void:
		visible = false
		compute_chosen.emit())


## Asks the player. `attacking` tells whether they attack or are attacked.
func ask(attacking: bool) -> void:
	_title.text = "Du greifst an" if attacking else "Du wirst angegriffen"
	visible = true


func is_asking() -> bool:
	return visible
