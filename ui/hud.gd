extends Control
class_name HUD

## Health bar, the spell bar with the shapes to draw, kill/death counters, the
## "Fireball!" popup and the death screen. The nodes are in hud.tscn.
## main/main.gd calls bind() once the player exists.

var message_tween: Tween
## spell display name -> SpellSlot
var slots: Dictionary = {}

const FOCUS_COLOR = Color(0.35, 0.6, 1.0)
const FOCUS_LOW_COLOR = Color(1.0, 0.55, 0.2)

var focus_is_low: bool = false

func _ready() -> void:
	$Health.add_theme_stylebox_override("background", flat_box(Color(0.1, 0.05, 0.05, 0.8)))
	$Health.add_theme_stylebox_override("fill", flat_box(Color(0.85, 0.15, 0.2)))
	$FocusBar.add_theme_stylebox_override("background", flat_box(Color(0.04, 0.06, 0.12, 0.8)))
	$FocusBar.add_theme_stylebox_override("fill", flat_box(FOCUS_COLOR))

	GameHandler.stats_changed.connect(update_stats)
	GameHandler.message_requested.connect(show_message)
	update_stats()

	QuestHandler.quest_changed.connect(update_quest_list)
	QuestHandler.quest_started.connect(_on_quest_started)
	QuestHandler.quest_completed.connect(_on_quest_completed)
	QuestHandler.quest_claimed.connect(_on_quest_claimed)
	update_quest_list()

func bind(player, gesture_canvas, casting):
	player.health.health_changed.connect(update_health.bind(player.health))
	update_health(player.health)
	player.spell_caster.spell_cast.connect(_on_spell_cast)
	player.spell_caster.cast_failed.connect(_on_cast_failed)
	casting.focus_changed.connect(update_focus)
	casting.focus_empty.connect(_on_focus_empty)
	update_focus(casting.focus, casting.max_focus)

	for spell in player.spell_caster.spells:
		var slot = SpellSlot.new()
		$Spells.add_child(slot)
		slot.setup(spell, find_template(gesture_canvas, spell.gesture_name), player.spell_caster)
		slots[spell.display_name] = slot

func find_template(gesture_canvas, gesture_name):
	for template in gesture_canvas.gesture_templates:
		if template.gesture_name.to_lower() == gesture_name.to_lower():
			return template
	return null

func update_health(health):
	$Health.max_value = health.max_health
	$Health.value = health.health
	$HealthLabel.text = "HP %d / %d" % [roundi(health.health), roundi(health.max_health)]

## The blue bar under the health. Orange when there is too little for slow motion.
func update_focus(current, maximum):
	$FocusBar.max_value = maximum
	$FocusBar.value = current
	var low = current < maximum * 0.25
	if low != focus_is_low:
		focus_is_low = low
		$FocusBar.add_theme_stylebox_override("fill", flat_box(FOCUS_LOW_COLOR if low else FOCUS_COLOR))

func _on_focus_empty():
	show_message("Out of focus!", FOCUS_LOW_COLOR)

func flat_box(color: Color) -> StyleBoxFlat:
	var box = StyleBoxFlat.new()
	box.bg_color = color
	return box

func update_stats():
	$Stats.text = "Kills: %d\nDeaths: %d" % [GameHandler.kills, GameHandler.deaths]

func _on_spell_cast(spell):
	if slots.has(spell.display_name):
		slots[spell.display_name].light_up()
	show_message(spell.display_name + "!", spell.color)

func _on_cast_failed(reason):
	show_message(reason, Color(0.75, 0.75, 0.8))

## The list of started quests in the top right corner. Green = done, go and hand it in.
func update_quest_list(_quest_id = ""):
	var list = $QuestList
	list.clear()
	var tracked = QuestHandler.get_tracked_quests()
	list.visible = tracked.size() > 0
	for quest in tracked:
		list.push_paragraph(HORIZONTAL_ALIGNMENT_RIGHT)
		if QuestHandler.get_status(quest.id) == QuestHandler.Status.COMPLETED:
			list.push_color(Color.CHARTREUSE)
			list.add_text("%s - done, go back!" % quest.title)
		else:
			list.push_color(Color.SANDY_BROWN)
			list.add_text("%s: %s  %d/%d" % [quest.title, quest.get_objective_text(), QuestHandler.get_count(quest.id), quest.amount])
		list.pop()
		list.pop()

func _on_quest_started(quest):
	show_message("Quest started: " + quest.title, Color(0.95, 0.75, 0.45))

func _on_quest_completed(quest):
	show_message("Quest complete: " + quest.title, Color(0.5, 1, 0.4))

func _on_quest_claimed(quest):
	show_message("Reward received!", Color(1, 0.88, 0.45))

func show_message(text, color):
	$Message.text = text
	$Message.modulate = Color(color.r, color.g, color.b, 1)
	if message_tween:
		message_tween.kill()
	message_tween = create_tween()
	message_tween.tween_interval(0.5)
	message_tween.tween_property($Message, "modulate:a", 0.0, 0.5)

func hide_death():
	create_tween().tween_property($DeathScreen, "color:a", 0.0, 0.5)

func show_death():
	$DeathScreen/Label.text = "You died...\nbut a cat always comes back.\n\nDeaths: %d    Kills this run: %d" % [GameHandler.deaths, GameHandler.kills]
	create_tween().tween_property($DeathScreen, "color:a", 0.7, 0.8)
