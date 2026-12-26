extends Node
class_name Main

## The permanent root of the game. It is always loaded and never replaced. It owns everything that
## has to survive going from one level to another, and the levels are children of it:
##
##   Main
##   |- World               the current level is a child of this node (swapped by change_level)
##   |- Player              ONE player for the whole game. It is moved into each level that loads,
##   |                      so health, max health and status are kept between levels
##   |- CastingController   right click focus, aiming and drawing spells
##   |- UI                  HUD, dialogue box, gesture canvas, aim reticle
##   |- Transition          the fade between levels
##
## A level is a scene in levels/ that extends Level. Anything can ask for another level with
##   GameHandler.level_change_requested.emit("res://levels/arena.tscn", "start")
## (LevelExit nodes do exactly that). Main then fades out, swaps the level and fades in.

@export_file("*.tscn") var first_level: String = "res://levels/hub.tscn"
## Where you wake up after dying.
@export_file("*.tscn") var respawn_level: String = "res://levels/hub.tscn"
@export var respawn_spawn: String = "start"
@export var death_screen_time: float = 2.4
## How far past the edge of the map the camera may go, so you see a bit of the darkness around it.
@export var camera_margin: float = 32.0

@onready var world = $World
@onready var player = $Player
@onready var casting = $CastingController
@onready var gesture_canvas = $UI/GestureCanvas
@onready var hud = $UI/HUD
@onready var aim_reticle = $UI/AimReticle
@onready var transition = $Transition
@onready var ambient = $Ambient

var current_level: Level
var is_changing_level: bool = false

func _ready() -> void:
	GameHandler.level_change_requested.connect(change_level)
	GameHandler.player_died.connect(_on_player_died)

	casting.setup(player, gesture_canvas, aim_reticle, ambient)
	hud.bind(player, gesture_canvas, casting)

	# the player stays hidden until there is a level to stand in
	player.hide()
	await change_level(first_level, "start", false)

## Fades out, swaps the level, puts the player at the spawn point and fades in.
## use_fade = false skips the fade OUT (the game starts from a black screen anyway).
func change_level(level_path: String, spawn_name: String = "start", use_fade: bool = true):
	if is_changing_level:
		return
	is_changing_level = true
	player.controls_enabled = false
	casting.enabled = false

	# the loading starts at once and goes on in a thread while the screen fades out
	ResourceLoader.load_threaded_request(level_path)
	if use_fade:
		await transition.fade_out()

	var level_scene = await wait_for_scene(level_path)
	if level_scene == null:
		push_error("Main: couldn't load the level '%s'" % level_path)
	else:
		unload_current_level()
		load_new_level(level_scene, spawn_name)

	await transition.fade_in()
	player.controls_enabled = true
	casting.enabled = true
	is_changing_level = false

## Waits until the threaded load is done. Returns the PackedScene, or null if it failed.
func wait_for_scene(level_path: String):
	while true:
		var status = ResourceLoader.load_threaded_get_status(level_path)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await get_tree().process_frame
		elif status == ResourceLoader.THREAD_LOAD_LOADED:
			return ResourceLoader.load_threaded_get(level_path)
		else:
			return null

func unload_current_level():
	if current_level == null:
		return
	# the player is not a part of the level, take it out before the level is freed
	if player.get_parent() != self:
		player.reparent(self, false)
	current_level.on_player_left()
	world.remove_child(current_level)
	current_level.queue_free()
	current_level = null

func load_new_level(level_scene: PackedScene, spawn_name: String):
	current_level = level_scene.instantiate() as Level
	if current_level == null:
		push_error("Main: the root of that scene doesn't extend Level")
		return
	world.add_child(current_level)

	# the player joins the level's Entities node so it is sorted by height with the NPCs and enemies
	player.reparent(current_level.entities, false)
	player.show()
	player.global_position = current_level.get_spawn_position(spawn_name)
	player.set_camera_limits(current_level.get_world_rect().grow(camera_margin))
	player.snap_camera()

	# the screen is black right now, so the new brightness can be set at once
	ambient.base_color = current_level.ambient_color

	if current_level.starts_run:
		GameHandler.start_run()
	current_level.on_player_entered(player)
	hud.show_message(current_level.level_name, Color(1, 1, 1))

func _on_player_died():
	casting.enabled = false
	hud.show_death()
	await get_tree().create_timer(death_screen_time).timeout
	# wait for a level change that was already going on
	while is_changing_level:
		await get_tree().process_frame

	player.revive()
	casting.refill_focus()
	hud.hide_death()
	await change_level(respawn_level, respawn_spawn)
