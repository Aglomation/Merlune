# Quests

Every quest is a file in `quests/library/` (a `QuestData`). Progress is counted automatically
and kept when the arena reloads, so dying doesn't reset quests.

## Add a quest
1. Duplicate a file in `library/`. Give it a new, unique `id`.
2. Fill in `objective`, `target` and `amount`:
   | Objective | `target` is | Example |
   |---|---|---|
   | KILL_ENEMIES | the enemy's `display_name` | `Ghost`, 8 |
   | CAST_SPELL | the spell's `display_name` | `Lava`, 3 |
   | ELEMENT_REACTION | the combo text | `Steam!`, 3 |
   Empty `target` = anything of that kind counts.
3. Set the rewards (`reward_heal`, `reward_max_health`, `reward_flag`).
4. Let an NPC use it in its dialogue file: `start_quest:your_id` and `claim_quest:your_id`
   (see dialogue/README.md).

Quests don't belong to an NPC, any NPC can start or hand in any quest.

## Status
`INACTIVE` -> `ACTIVE` (the NPC starts it) -> `COMPLETED` (the objective is done) -> `CLAIMED`
(the NPC hands out the reward). Active and completed quests show in the list in the top right corner.

## New kind of objective
Add a value to `Objective` in `quest_data.gd`, emit a signal from the game (see `GameHandler`),
and call `QuestHandler.register_event(QuestData.Objective.YOUR_VALUE, "name")` from a handler
at the bottom of `quest_handler.gd`.
