extends StaticBody2D
class_name NPC

## Something you can walk up to and talk to (press the talk key when the prompt shows).
## What it says comes from its dialogue file, see dialogue/README.md.
## To make a new NPC: make an inherited scene of npc.tscn (like dog.tscn), set the exports
## below, change the sprite and write a JSON file in npcs/conversations/.

## Used for flags and "times_talked", so it has to be unique.
@export var npc_id: String = "npc"
## Shown in the dialogue box.
@export var npc_name: String = "NPC"
## Picture in the dialogue box. Empty = the sprite is used.
@export var portrait: Texture2D
@export var dialogue_file: JSON

@onready var sprite = $Sprite2D

var dialogue: Dictionary = {}
var player_nearby: bool = false

func _ready() -> void:
	add_to_group("NPC")
	if portrait == null:
		portrait = sprite.texture

	if dialogue_file == null || !(dialogue_file.data is Dictionary):
		push_warning("NPC '%s' has no valid dialogue file" % npc_id)
	else:
		dialogue = dialogue_file.data
		DialogueManager.validate_dialogue(dialogue, npc_id)

	$TalkZone.body_entered.connect(_on_talk_zone_body_entered)
	$TalkZone.body_exited.connect(_on_talk_zone_body_exited)
	# hides the prompt during the conversation and shows it again after
	DialogueManager.conversation_started.connect(update_prompt)
	DialogueManager.conversation_ended.connect(update_prompt)
	update_prompt()

# _unhandled_input so the dialogue box gets the key first when a conversation is open
func _unhandled_input(event: InputEvent) -> void:
	if !player_nearby || DialogueManager.is_active:
		return
	if !event.is_action_pressed("talk"):
		return
	# can't talk while aiming (right click held) or while the controls are off (level change)
	if Input.is_action_pressed("mouse_right"):
		return
	var player = get_tree().get_first_node_in_group("Player")
	if player == null || !player.controls_enabled:
		return
	get_viewport().set_input_as_handled()
	DialogueManager.start_conversation(self)

func update_prompt():
	$Prompt.visible = player_nearby && !DialogueManager.is_active
	if $Prompt.visible:
		var key = InputMap.action_get_events("talk")[0].as_text_physical_keycode()
		$Prompt.text = "[%s] %s" % [key, npc_name]

func _on_talk_zone_body_entered(body: Node2D) -> void:
	if body.is_in_group("Player"):
		player_nearby = true
		update_prompt()

func _on_talk_zone_body_exited(body: Node2D) -> void:
	if body.is_in_group("Player"):
		player_nearby = false
		update_prompt()
