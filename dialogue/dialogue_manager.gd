extends Node

## Runs conversations (autoload "DialogueManager"). It decides WHAT an NPC says, the UI
## (dialogue_box.gd) only shows it. How to write dialogue files: see dialogue/README.md.
##
## An NPC's dialogue file has a list of "talks". When you talk to the NPC the first talk whose
## conditions are all true is played. Put the specific talks first and a talk without conditions
## last as the fallback.

signal conversation_started
## page = { speaker, text, portrait, choices }. choices is an Array of strings (can be empty).
signal page_changed(page)
signal conversation_ended

const QUEST_STATES = ["inactive", "active", "completed", "claimed"]
## Things a condition can compare with a number, for example "deaths >= 3".
const VARIABLES = ["deaths", "kills", "total_kills", "hp", "hp_percent", "max_hp", "times_talked", "quests_claimed"]
const ACTIONS = ["start_quest", "claim_quest", "set_flag", "clear_flag", "heal", "max_health"]

## flag name -> true. Flags are the NPCs' memory ("met_dog"). They survive scene reloads.
var flags: Dictionary = {}
## npc id -> how many times you have talked to it
var times_talked: Dictionary = {}

var is_active: bool = false
var current_npc: Node
var pages: Array = []
var page_index: int = 0
var current_choices: Array = []
var actions_at_end: Array = []

# ---------------------------------------------------------------- flags

func set_flag(flag_name: String):
	flags[flag_name] = true

func clear_flag(flag_name: String):
	flags.erase(flag_name)

func has_flag(flag_name: String) -> bool:
	return flags.has(flag_name)

# ---------------------------------------------------------------- running a conversation

## `npc` needs: npc_id, npc_name, portrait and dialogue (the parsed JSON, see npcs/npc.gd).
func start_conversation(npc):
	if is_active:
		return
	var talk = pick_talk(npc)
	if talk == null:
		push_warning("DialogueManager: no talk matched for '%s' (add a talk without 'if' as fallback)" % npc.npc_id)
		return

	current_npc = npc
	pages = talk.get("pages", []).duplicate(true)
	actions_at_end = talk.get("do", [])
	page_index = 0
	is_active = true
	# counted AFTER the talk was picked, so "times_talked == 0" means the first time
	times_talked[npc.npc_id] = times_talked.get(npc.npc_id, 0) + 1

	conversation_started.emit()
	if pages.is_empty():
		end_conversation()
	else:
		show_page()

## First talk where every condition is true.
func pick_talk(npc):
	for talk in npc.dialogue.get("talks", []):
		if conditions_pass(talk.get("if", []), npc):
			return talk
	return null

func show_page():
	var page = pages[page_index]
	var speaker = page.get("speaker", current_npc.npc_name)
	current_choices = page.get("choices", [])

	var choice_texts = []
	for choice in current_choices:
		choice_texts.append(fill_in_values(choice.get("text", "...")))

	page_changed.emit({
		"speaker": speaker,
		"text": fill_in_values(pick_text(page.get("say", "..."))),
		# a different speaker (a narrator) has no portrait
		"portrait": current_npc.portrait if speaker == current_npc.npc_name else null,
		"choices": choice_texts,
	})

## Go to the next page. Does nothing while the player has to pick a choice.
func advance():
	if !is_active || current_choices.size() > 0:
		return
	go_to_next_page()

func choose(index: int):
	if !is_active || index < 0 || index >= current_choices.size():
		return
	var choice = current_choices[index]
	current_choices = []

	run_actions(choice.get("do", []))
	# "reply" is shown as an extra page directly after the choice
	var reply = choice.get("reply")
	if reply != null:
		pages.insert(page_index + 1, {"say": reply})
	go_to_next_page()

func has_choices() -> bool:
	return current_choices.size() > 0

func go_to_next_page():
	page_index += 1
	if page_index >= pages.size():
		end_conversation()
	else:
		show_page()

func end_conversation():
	is_active = false
	current_choices = []
	run_actions(actions_at_end)
	actions_at_end = []
	conversation_ended.emit()

## "say" can be one text or a list of texts. A list picks a random one every time.
func pick_text(say):
	if say is Array:
		if say.is_empty():
			return "..."
		return say.pick_random()
	return str(say)

## Replaces {deaths}, {kills}, {total_kills}, {hp}, {quests_claimed} and {progress:quest_id}.
func fill_in_values(text: String) -> String:
	var values = {
		"deaths": GameHandler.deaths,
		"kills": GameHandler.kills,
		"total_kills": GameHandler.total_kills,
		"hp": get_variable("hp", null),
		"quests_claimed": QuestHandler.count_claimed(),
	}
	for quest_id in QuestHandler.quests:
		values["progress:" + quest_id] = "%d/%d" % [QuestHandler.get_count(quest_id), QuestHandler.quests[quest_id].amount]
	return text.format(values)

# ---------------------------------------------------------------- conditions

func conditions_pass(conditions, npc) -> bool:
	# a single text works too, not only a list
	if conditions is String:
		conditions = [conditions]
	for condition in conditions:
		if !check_condition(condition, npc):
			return false
	return true

## Turns a condition text into a Dictionary. "valid" is false if the text isn't understood.
##   flag:met_dog                 !flag:met_dog
##   quest:ghost_hunt active      (inactive / active / completed / claimed)
##   deaths >= 3                  (variables in VARIABLES, operators >= <= == != > <)
## A ! in front means "not".
func parse_condition(text: String) -> Dictionary:
	var result = {"valid": false, "negate": false, "kind": "", "name": "", "operator": "", "number": 0.0, "state": ""}
	var body = text.strip_edges()
	if body.begins_with("!"):
		result["negate"] = true
		body = body.substr(1).strip_edges()

	if body.begins_with("flag:"):
		result["kind"] = "flag"
		result["name"] = body.substr(5).strip_edges()
		result["valid"] = result["name"] != ""
	elif body.begins_with("quest:"):
		var parts = body.substr(6).split(" ", false)
		if parts.size() == 2 && QUEST_STATES.has(parts[1].to_lower()):
			result["kind"] = "quest"
			result["name"] = parts[0]
			result["state"] = parts[1].to_lower()
			result["valid"] = true
	else:
		var regex = RegEx.create_from_string("^(\\w+)\\s*(>=|<=|==|!=|>|<)\\s*(-?\\d+(?:\\.\\d+)?)$")
		var found = regex.search(body)
		if found && VARIABLES.has(found.get_string(1)):
			result["kind"] = "compare"
			result["name"] = found.get_string(1)
			result["operator"] = found.get_string(2)
			result["number"] = float(found.get_string(3))
			result["valid"] = true
	return result

func check_condition(text: String, npc) -> bool:
	var condition = parse_condition(text)
	if !condition["valid"]:
		push_warning("DialogueManager: don't understand the condition '%s'" % text)
		return false

	var result = false
	match condition["kind"]:
		"flag":
			result = has_flag(condition["name"])
		"quest":
			result = QuestHandler.get_status_name(condition["name"]) == condition["state"]
		"compare":
			var value = get_variable(condition["name"], npc)
			var number = condition["number"]
			match condition["operator"]:
				">=": result = value >= number
				"<=": result = value <= number
				"==": result = is_equal_approx(value, number)
				"!=": result = !is_equal_approx(value, number)
				">": result = value > number
				"<": result = value < number
	return !result if condition["negate"] else result

func get_variable(variable_name: String, npc):
	var player = get_tree().get_first_node_in_group("Player")
	match variable_name:
		"deaths":
			return GameHandler.deaths
		"kills":
			return GameHandler.kills
		"total_kills":
			return GameHandler.total_kills
		"quests_claimed":
			return QuestHandler.count_claimed()
		"times_talked":
			return times_talked.get(npc.npc_id, 0) if npc else 0
		"hp":
			return roundi(player.health.health) if player else 0
		"max_hp":
			return roundi(player.health.max_health) if player else 0
		"hp_percent":
			return player.health.health / player.health.max_health * 100.0 if player else 0.0
	return 0

# ---------------------------------------------------------------- actions

## Actions are texts like "start_quest:ghost_hunt" or "heal:25". See ACTIONS.
func run_actions(actions):
	if actions is String:
		actions = [actions]
	for action in actions:
		run_action(action)

func run_action(text: String):
	var parts = text.split(":", true, 1)
	var verb = parts[0].strip_edges()
	var argument = parts[1].strip_edges() if parts.size() > 1 else ""
	var player = get_tree().get_first_node_in_group("Player")

	match verb:
		"start_quest":
			QuestHandler.start_quest(argument)
		"claim_quest":
			QuestHandler.claim_quest(argument)
		"set_flag":
			set_flag(argument)
		"clear_flag":
			clear_flag(argument)
		"heal":
			if player:
				player.heal(float(argument))
		"max_health":
			if player:
				player.increase_max_health(float(argument))
		_:
			push_warning("DialogueManager: don't know the action '%s'" % text)

# ---------------------------------------------------------------- checking dialogue files

## Called by an NPC when it loads, prints a warning for everything that looks wrong
## (typos in conditions, actions or quest names) so mistakes show up right away.
func validate_dialogue(dialogue: Dictionary, npc_id: String):
	var talks = dialogue.get("talks", [])
	if talks.is_empty():
		push_warning("Dialogue '%s' has no talks" % npc_id)
	if talks.size() > 0 && talks[-1].has("if"):
		push_warning("Dialogue '%s': the last talk has conditions. If none match the NPC says nothing, add a talk without 'if' last" % npc_id)

	for talk in talks:
		var conditions = talk.get("if", [])
		if conditions is String:
			conditions = [conditions]
		for condition in conditions:
			validate_condition(condition, npc_id)
		validate_actions(talk.get("do", []), npc_id)
		for page in talk.get("pages", []):
			for choice in page.get("choices", []):
				validate_actions(choice.get("do", []), npc_id)

func validate_condition(text: String, npc_id: String):
	var condition = parse_condition(text)
	if !condition["valid"]:
		push_warning("Dialogue '%s': don't understand the condition '%s'" % [npc_id, text])
	elif condition["kind"] == "quest" && !QuestHandler.has_quest(condition["name"]):
		push_warning("Dialogue '%s': the condition '%s' uses a quest that doesn't exist" % [npc_id, text])

func validate_actions(actions, npc_id: String):
	if actions is String:
		actions = [actions]
	for action in actions:
		var parts = action.split(":", true, 1)
		if !ACTIONS.has(parts[0].strip_edges()):
			push_warning("Dialogue '%s': don't know the action '%s'" % [npc_id, action])
		elif parts[0].strip_edges().ends_with("_quest") && (parts.size() < 2 || !QuestHandler.has_quest(parts[1].strip_edges())):
			push_warning("Dialogue '%s': the action '%s' uses a quest that doesn't exist" % [npc_id, action])
