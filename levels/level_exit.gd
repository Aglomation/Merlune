extends Area2D
class_name LevelExit

## A glowing circle on the ground. Walk into it to go to another level.
## Set target_level to the scene and target_spawn to the name of a Marker2D in that level's SpawnPoints.

@export_file("*.tscn") var target_level: String = ""
@export var target_spawn: String = "start"
## Text above the circle.
@export var label_text: String = ""
@export var color: Color = Color(0.7, 0.55, 1.0)

## Right after a level loads the player is not able to trigger it, otherwise arriving next to
## an exit would send you straight back.
const ARM_DELAY = 0.8

var armed: bool = false
var time_alive: float = 0.0

func _ready() -> void:
	$Label.text = label_text
	$Glow.color = color
	body_entered.connect(_on_body_entered)
	await get_tree().create_timer(ARM_DELAY).timeout
	armed = true
	# the player may already be standing in it
	for body in get_overlapping_bodies():
		_on_body_entered(body)

func _process(delta: float) -> void:
	time_alive += delta
	queue_redraw()

func _draw() -> void:
	var pulse = 0.5 + 0.5 * sin(time_alive * 3.0)
	draw_circle(Vector2.ZERO, 18.0, Color(color.r, color.g, color.b, 0.12 + 0.08 * pulse))
	draw_arc(Vector2.ZERO, 18.0, 0.0, TAU, 32, Color(color.r, color.g, color.b, 0.6 + 0.3 * pulse), 1.5)
	draw_arc(Vector2.ZERO, 11.0 + 2.0 * pulse, 0.0, TAU, 24, Color(color.r, color.g, color.b, 0.5), 1.0)

func _on_body_entered(body: Node2D) -> void:
	if !armed || target_level == "" || !body.is_in_group("Player"):
		return
	armed = false
	GameHandler.level_change_requested.emit(target_level, target_spawn)
