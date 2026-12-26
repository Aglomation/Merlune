extends Resource
class_name RoomWave

## One wave of enemies in a WaveRoom. Add them in the WaveRoom's `waves` list in the inspector
## (New RoomWave), the first one in the list comes first.

## Each enemy of the wave is picked at random from these.
@export var enemies: Array[PackedScene] = []
@export var count: int = 4
## Seconds between each enemy of the wave appearing (so they don't all pop up at once).
@export var spawn_interval: float = 0.4
## Seconds of calm before the wave starts.
@export var delay_before: float = 1.2
