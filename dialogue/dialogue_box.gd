extends Control
class_name DialogueBox

## The box at the bottom of the screen that shows the conversation. It only displays what
## DialogueManager sends and passes your key presses back. The game is paused while it is open.
##
## Controls: talk key / skip key / left click = next page (or show all text at once while it types),
## 1-4 or clicking a button = pick a choice.

const CHARACTERS_PER_SECOND = 60.0

@onready var portrait = $Panel/Row/Portrait
@onready var name_label = $Panel/Row/Column/NameLabel
@onready var message = $Panel/Row/Column/Message
@onready var choices_box = $Panel/Row/Column/Choices
@onready var hint = $Panel/Row/Column/Hint

var typed_characters: float = 0.0
var is_typing: bool = false

func _ready() -> void:
	hide()
	DialogueManager.conversation_started.connect(_on_conversation_started)
	DialogueManager.page_changed.connect(_on_page_changed)
	DialogueManager.conversation_ended.connect(_on_conversation_ended)

func _on_conversation_started():
	get_tree().paused = true
	show()

func _on_conversation_ended():
	get_tree().paused = false
	hide()

func _on_page_changed(page):
	name_label.text = page["speaker"]
	message.text = page["text"]
	message.visible_characters = 0
	typed_characters = 0.0
	is_typing = true

	portrait.texture = page["portrait"]
	portrait.visible = page["portrait"] != null

	for button in choices_box.get_children():
		button.queue_free()
	for i in page["choices"].size():
		var button = Button.new()
		button.text = "%d. %s" % [i + 1, page["choices"][i]]
		button.add_theme_font_size_override("font_size", 10)
		button.pressed.connect(DialogueManager.choose.bind(i))
		choices_box.add_child(button)
	choices_box.hide()
	hint.hide()

func _process(delta: float) -> void:
	if !visible || !is_typing:
		return
	# unscaled time, the game can be in slow motion
	typed_characters += delta / max(Engine.time_scale, 0.01) * CHARACTERS_PER_SECOND
	message.visible_characters = int(typed_characters)
	if message.visible_characters >= message.get_total_character_count():
		finish_typing()

## Shows all the text, then the choices (or the hint if there are none).
func finish_typing():
	is_typing = false
	message.visible_characters = -1
	if DialogueManager.has_choices():
		choices_box.show()
	else:
		hint.show()

func _input(event: InputEvent) -> void:
	if !visible:
		return

	var wants_next = event.is_action_pressed("talk") || event.is_action_pressed("skip_text")
	if event is InputEventMouseButton && event.button_index == MOUSE_BUTTON_LEFT && event.pressed:
		wants_next = !DialogueManager.has_choices()

	if wants_next:
		# stops the same key press from starting the conversation again
		get_viewport().set_input_as_handled()
		if is_typing:
			finish_typing()
		else:
			DialogueManager.advance()
	elif event is InputEventKey && event.pressed && !event.echo && !is_typing:
		var choice_index = event.keycode - KEY_1
		if choice_index >= 0 && choice_index < choices_box.get_child_count():
			get_viewport().set_input_as_handled()
			DialogueManager.choose(choice_index)
