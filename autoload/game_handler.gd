extends Node

## Global state and events that have to survive a scene reload (autoload "GameHandler").
## When the player dies the arena is reloaded, but the death counter keeps going.
## The quest and dialogue systems listen to the signals below.

signal player_died
## enemy_name is the display_name of the Enemy scene ("Ghost", "Phantom").
signal enemy_died(enemy_name, position)
## spell_name is the display_name of the SpellData ("Fireball").
signal spell_cast(spell_name)
## reaction_name is the text shown for the combo ("Steam!", "Doused", "Shocked!").
signal element_reaction(reaction_name)
## Ask Main to go to another level. LevelExit nodes emit this. spawn_name is a Marker2D in the
## level's SpawnPoints node ("start").
signal level_change_requested(level_path, spawn_name)
## Show a short message in the middle of the screen (the HUD listens). Used by WaveRoom.
signal message_requested(text, color)
## A WaveRoom was won. room_name is the room_name set on the WaveRoom. For quests later.
signal room_cleared(room_name)
signal stats_changed

var deaths: int = 0
## Kills in the current run. Reset every time the arena starts.
var kills: int = 0
## Kills in total, never reset.
var total_kills: int = 0

func _ready() -> void:
	enemy_died.connect(_on_enemy_died)
	player_died.connect(_on_player_died)

func start_run() -> void:
	kills = 0
	stats_changed.emit()

func _on_enemy_died(_enemy_name, _position):
	kills += 1
	total_kills += 1
	stats_changed.emit()

func _on_player_died():
	deaths += 1
	stats_changed.emit()
