extends Resource
class_name QuestData

## One quest. Make a new quest by duplicating a file in quests/library/ and changing the values.
## Quests don't have a giver: any NPC can start or hand in any quest from its dialogue file
## (see dialogue/README.md).

enum Objective { KILL_ENEMIES, CAST_SPELL, ELEMENT_REACTION }

## Unique name. This is what dialogue files use ("start_quest:ghost_hunt").
@export var id: String = ""
@export var title: String = "Quest"
@export_multiline var description: String = ""

@export_category("Objective")
@export var objective: Objective = Objective.KILL_ENEMIES
## What counts. For KILL_ENEMIES the enemy's display_name ("Ghost"), for CAST_SPELL the spell's
## display_name ("Lava"), for ELEMENT_REACTION the combo text ("Steam!").
## Empty = anything of that kind counts.
@export var target: String = ""
@export var amount: int = 1
## Text in the quest list, for example "Defeat Ghosts". Empty = made from the fields above.
@export var objective_text: String = ""

@export_category("Reward")
## Applied when the quest is claimed (the NPC's dialogue does "claim_quest:id").
@export var reward_heal: float = 0.0
@export var reward_max_health: float = 0.0
## A dialogue flag that gets set when the quest is claimed, so NPCs can react to it.
@export var reward_flag: String = ""

func get_objective_text() -> String:
	if objective_text != "":
		return objective_text
	var what = target if target != "" else "anything"
	match objective:
		Objective.KILL_ENEMIES:
			return "Defeat %s" % what
		Objective.CAST_SPELL:
			return "Cast %s" % what
		Objective.ELEMENT_REACTION:
			return "Trigger %s" % what
	return title
