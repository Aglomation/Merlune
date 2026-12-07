# Dialogue and NPCs

Walk up to an NPC and press **F** to talk. Space, F or a left click goes to the next page,
1-4 (or clicking) picks a choice. The game is paused while you talk.

```
npcs/
  npc.gd, npc.tscn      the base NPC (walk-up zone, prompt, talks via DialogueManager)
  dog.tscn, owl.tscn    inherited scenes: sprite + name + dialogue file
  conversations/        ONE JSON FILE PER NPC  <- what they say
dialogue/
  dialogue_manager.gd   autoload, picks what to say and runs actions
  dialogue_box.gd/.tscn the box on screen
```

## Add a new NPC
1. Make an inherited scene of `npcs/npc.tscn` (copy `dog.tscn`). Set `npc_id` (unique), `npc_name`, change the sprite.
2. Copy `npcs/conversations/dog.json`, rename it, write your talks and drag it into `Dialogue File`.
3. Put the scene in a level's `Entities` node (for example `levels/hub.tscn`).

The game prints a warning in the Output panel when a dialogue file has a typo (unknown condition,
action or quest), so check the panel the first time you run it.

## How a conversation file works
A file is a list of **talks**. When you talk to the NPC, the **first talk whose conditions are all
true** is played. Order matters: put the special cases first and a talk with no `if` last.

```json
{
  "talks": [
    {
      "if": ["!flag:met_dog"],
      "pages": [
        { "say": "Hrrgh... a cat?" },
        { "say": "Want some advice?",
          "choices": [
            { "text": "Sure.",  "reply": "Smart cat." },
            { "text": "No.",    "do": ["set_flag:dog_declined"], "reply": "Suit yourself." }
          ]
        }
      ],
      "do": ["set_flag:met_dog"]
    },
    { "pages": [ { "say": ["Stay sharp.", "Something's coming."] } ] }
  ]
}
```

| Field | Where | What |
|---|---|---|
| `if` | talk | list of conditions, all have to be true. Leave out = always |
| `pages` | talk | the pages shown one after another |
| `do` | talk | actions that run when the conversation ends |
| `say` | page | the text. A **list** picks a random one every time |
| `speaker` | page | someone else talking (no portrait is shown) |
| `choices` | page | buttons. The conversation waits until one is picked |
| `text` / `reply` / `do` | choice | button text / extra page right after / actions that run immediately |

## Conditions (`if`)
Put `!` in front to mean "not".

| Condition | True when |
|---|---|
| `flag:met_dog` | the flag has been set |
| `quest:ghost_hunt active` | the quest has that status: `inactive`, `active`, `completed` (done, not handed in), `claimed` |
| `deaths >= 3` | compares a number. Use `>= <= == != > <` |

Numbers you can use: `deaths`, `kills` (this run), `total_kills`, `hp`, `hp_percent`, `max_hp`,
`times_talked` (to this NPC, 0 the first time), `quests_claimed`.

## Actions (`do`)
| Action | Does |
|---|---|
| `start_quest:ghost_hunt` | starts the quest |
| `claim_quest:ghost_hunt` | gives the reward (only if it is completed) |
| `set_flag:name` / `clear_flag:name` | the NPCs' memory |
| `heal:25` | heals the player |
| `max_health:10` | raises max health |

## Values in the text
`{deaths}`, `{kills}`, `{total_kills}`, `{hp}`, `{quests_claimed}` and `{progress:ghost_hunt}`
(shows for example `3/8`) are replaced when the text is shown.

## Patterns
- **Offer a quest, remember a "no":** talk 1 `quest:x inactive`, `!flag:declined` with a choice that
  does `start_quest:x` or `set_flag:declined`. Talk 2 `quest:x inactive`, `flag:declined` offers it again.
- **Hand in a quest:** the FIRST talk: `"if": ["quest:x completed"]`, `"do": ["claim_quest:x"]`.
- **Remember the first meeting:** `"if": ["!flag:met_dog"]` and `"do": ["set_flag:met_dog"]`.
- **React to the death loop:** `"if": ["deaths >= 6"]` above `"if": ["deaths >= 3"]`.
