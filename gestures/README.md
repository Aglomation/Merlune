# Gestures

How drawing a spell works: `gesture_canvas.gd` collects the mouse movement, `gesture_recognizer.gd`
compares it with the templates, the best match decides which spell is cast.

```
gesture_canvas.gd       mouse input, the line you see while drawing, tells the game what you drew
gesture_recognizer.gd   the matching ($1 style: resample, normalize, average distance)
gesture_template.gd     what a template is (a .tres file)
templates/              the shapes spells use, plus old test shapes
decoys/                 shapes that do NOTHING, see below
```

## Settings on a template
| Field | What it does |
|---|---|
| `max_score` | highest score that still counts (lower = stricter). 0 = use the canvas default (0.20). A straight line needs a low number, otherwise almost everything matches it |
| `rotation_tolerance_deg` | how many degrees the drawing may be turned and still match (tried in steps of 10). People never draw perfectly straight, so the spells use 20 (the bolt 30). The Line decoy uses 90 so any direction counts. Every 10 degrees adds work, so don't go higher than needed |
| `allow_flipped_h` | the mirrored shape counts too (the bolt can lean either way) |
| `is_closed_shape` | loops: can be started anywhere, and going a bit too far at the end is fine |
| `bidirectional` | can be drawn in either direction |

## Decoys
A shape that is not a spell is still matched against the spells and may get "close enough" (a circle looks
a bit like a heart). The fix is to ALSO give the recognizer the shapes people doodle: a circle, a square...
If the drawing looks more like the circle it becomes "Circle", which no spell uses, and nothing is cast.
Add a decoy for any doodle that keeps casting something by accident. Decoys go in `GestureCanvas`
`gesture_templates` (in main/main.tscn) like the other templates. Give them a `max_score` of about 0.12
so they only win when the drawing really is that shape.

The decoys now: circle, square, triangle, arc, wave, spiral and **line**. The line is there because lightning
used to BE a line and a quick flick in any direction cast it. Now a flick is "Line" and casts nothing.

## The spell shapes and how easy they are
| Shape | Spell | max_score | rotation |
|---|---|---|---|
| Star (5 points, one stroke) | Fireball | 0.22 | 20 |
| Water drop, point at the top | Water Splash | 0.14 | 20 |
| Heart | Heal | 0.15 | 20 |
| Zigzag `/\/\` | Lava | 0.17 | 20 |
| Lightning bolt: down-left, across, down-left | Lightning | 0.15 | 30, mirrored ok |

These were tuned by copying the recognizer to Python and feeding it thousands of computer-made "human" drawings
(tilted, stretched, wobbly, rounded corners, not quite closed). With messy drawings every spell is recognized
about 9 times out of 10 (it was 7-8 for lava, water and star before), and the wrong spell comes out rarely
(the worst pair is heart/drop, about 1 in 12 messy hearts become water).

Things that mattered the most:
- **Rotation tolerance.** Nobody draws a star perfectly upright. Allowing 20 degrees made the biggest difference.
- **The water template has to look like what people draw.** The old drop was a bottle shape (long thin neck,
  flat bottom), so real drops matched the heart about as well as the drop. A round teardrop fixed that.
- **Simple shapes need a strict limit or a decoy.** That's why the line decoy exists.

If you draw a template yourself in the gesture maker, draw it the way you'd draw it fast in the game, not
carefully. The recognizer compares with the template, so a "perfect" template that nobody actually draws is
harder to hit.

## Tuning
Turn on `debug_print` on the GestureCanvas to see in the Output panel what a drawing was matched with and
the score. Good drawings of a spell score around 0.05-0.1, so a limit just above that works well.
