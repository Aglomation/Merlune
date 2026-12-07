extends Node

## Keeps track of every quest (autoload "QuestHandler").
## Quests are QuestData files in quests/library/. Progress is counted from GameHandler's signals,
## and it survives scene reloads, so dying doesn't reset your quests.
##
## Status flow:  INACTIVE -> ACTIVE (start_quest) -> COMPLETED (objective done) -> CLAIMED (claim_quest)

signal quest_changed(quest_id)
signal quest_started(quest)
signal quest_completed(quest)
signal quest_claimed(quest)

enum Status { INACTIVE, ACTIVE, COMPLETED, CLAIMED }

const QUEST_FOLDER = "res://quests/library/"

## quest id -> QuestData
var quests: Dictionary = {}
## quest id -> { "status": Status, "count": int }
var progress: Dictionary = {}

func _ready() -> void:
	load_quests()
	GameHandler.enemy_died.connect(_on_enemy_died)
	GameHandler.spell_cast.connect(_on_spell_cast)
	GameHandler.element_reaction.connect(_on_element_reaction)

func load_quests():
	quests.clear()
	for file_name in DirAccess.get_files_at(QUEST_FOLDER):
		# in an exported game the files are called something.tres.remap
		var clean_name = file_name.trim_suffix(".remap")
		if !clean_name.ends_with(".tres"):
			continue
		var quest = load(QUEST_FOLDER + clean_name)
		if !(quest is QuestData) || quest.id == "":
			push_warning("QuestHandler: %s is not a quest with an id" % clean_name)
			continue
		quests[quest.id] = quest

func has_quest(quest_id: String) -> bool:
	return quests.has(quest_id)

func get_status(quest_id: String):
	return progress.get(quest_id, {}).get("status", Status.INACTIVE)

## "inactive", "active", "completed" or "claimed". This is what dialogue conditions compare with.
func get_status_name(quest_id: String) -> String:
	return Status.keys()[get_status(quest_id)].to_lower()

func get_count(quest_id: String) -> int:
	return progress.get(quest_id, {}).get("count", 0)

func start_quest(quest_id: String):
	if !quests.has(quest_id):
		push_warning("QuestHandler: there is no quest called '%s'" % quest_id)
		return
	if get_status(quest_id) != Status.INACTIVE:
		return
	progress[quest_id] = {"status": Status.ACTIVE, "count": 0}
	quest_started.emit(quests[quest_id])
	quest_changed.emit(quest_id)

## Gives the reward. Only works once the objective is done.
func claim_quest(quest_id: String):
	if get_status(quest_id) != Status.COMPLETED:
		return
	var quest = quests[quest_id]
	progress[quest_id]["status"] = Status.CLAIMED

	var player = get_tree().get_first_node_in_group("Player")
	if player:
		if quest.reward_max_health > 0:
			player.increase_max_health(quest.reward_max_health)
		if quest.reward_heal > 0:
			player.heal(quest.reward_heal)
	if quest.reward_flag != "":
		DialogueManager.set_flag(quest.reward_flag)

	quest_claimed.emit(quest)
	quest_changed.emit(quest_id)

func count_claimed() -> int:
	var claimed = 0
	for quest_id in progress:
		if progress[quest_id]["status"] == Status.CLAIMED:
			claimed += 1
	return claimed

## The quests that should be shown in the quest list: started but not handed in yet.
func get_tracked_quests() -> Array:
	var list = []
	for quest_id in quests:
		var status = get_status(quest_id)
		if status == Status.ACTIVE || status == Status.COMPLETED:
			list.append(quests[quest_id])
	return list

## Adds 1 to every active quest that wants this kind of event.
func register_event(objective, event_name: String):
	for quest_id in quests:
		if get_status(quest_id) != Status.ACTIVE:
			continue
		var quest = quests[quest_id]
		if quest.objective != objective:
			continue
		if quest.target != "" && quest.target.to_lower() != event_name.to_lower():
			continue

		progress[quest_id]["count"] += 1
		if progress[quest_id]["count"] >= quest.amount:
			progress[quest_id]["status"] = Status.COMPLETED
			quest_completed.emit(quest)
		quest_changed.emit(quest_id)

func _on_enemy_died(enemy_name, _position):
	register_event(QuestData.Objective.KILL_ENEMIES, enemy_name)

func _on_spell_cast(spell_name):
	register_event(QuestData.Objective.CAST_SPELL, spell_name)

func _on_element_reaction(reaction_name):
	register_event(QuestData.Objective.ELEMENT_REACTION, reaction_name)
