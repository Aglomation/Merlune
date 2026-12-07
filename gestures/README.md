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
| `max_score` | highest score that still counts (lower = stricter). 0 = use the canvas default (0.20). A straight line needs a low number (0.08), otherwise almost everything matches it |
| `rotation_tolerance_deg` | how many degrees the drawing may be turned. A line uses 90 so any direction works. Keep it low (or 0) for closed shapes, it makes matching slower |
| `is_closed_shape` | loops: can be started anywhere, and going a bit too far at the end is fine |
| `bidirectional` | can be drawn in either direction |

## Decoys
A shape that is not a spell is still matched against the spells and may get "close enough" (a circle looks
a bit like a heart). The fix is to ALSO give the recognizer the shapes people doodle: a circle, a square...
If the drawing looks more like the circle it becomes "Circle", which no spell uses, and nothing is cast.
Add a decoy for any doodle that keeps casting something by accident. Decoys go in `GestureCanvas`
`gesture_templates` (in main/main.tscn) like the other templates. Give them a `max_score` of about 0.1
so they only win when the drawing really is that shape.

## Tuning
Turn on `debug_print` on the GestureCanvas to see in the Output panel what a drawing was matched with and
the score. Good drawings of a spell score around 0.05-0.1, so a limit just above that works well.
