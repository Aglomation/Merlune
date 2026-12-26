extends RefCounted
class_name LevelGrid

## Knows which cells of a level you can walk on. Built from the level's Ground TileMapLayer when
## the level loads (see level.gd), so the map is whatever you painted:
##
##   painted tile                      -> walkable
##   nothing painted                   -> wall
##   tile with "blocks_walking" ticked -> wall (water has it, set in levels/ground_tileset.tres)
##
## Used for three things:
##   1. the invisible walls along the edge of the walkable area (wall_rects, built by Level)
##   2. enemy pathfinding with A*, so enemies walk around walls instead of into them (find_path)
##   3. finding places where enemies can spawn (random_point_near / random_point_anywhere)

const BLOCKS_WALKING = "blocks_walking"
const NEIGHBOURS_4 = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
const NEIGHBOURS_8 = [
	Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1),
	Vector2i(-1, 0), Vector2i(1, 0),
	Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1),
]

var ground: TileMapLayer
## Every cell in the grid is solid except the walkable ones. Godot's AStarGrid2D does the path search.
var astar = AStarGrid2D.new()
var walkable_cells: Array[Vector2i] = []
## The walkable cells as painted, before any door closed. Doors can only block these.
var painted_walkable: Dictionary = {}
## Cell -> area number. Two cells with the same number are connected by walkable cells, so something
## standing on one can walk to the other. Used so enemies don't spawn on an island they can't leave.
var area_of_cell: Dictionary = {}

func _init(ground_layer: TileMapLayer):
	ground = ground_layer
	var tile_set = ground.tile_set
	var tile_set_has_blocking = tile_set.get_custom_data_layer_by_name(BLOCKS_WALKING) != -1

	# one cell bigger on every side than the painted map, so the walls around the edge are inside the grid too
	astar.region = ground.get_used_rect().grow(1)
	astar.cell_size = Vector2(tile_set.tile_size)
	# diagonal steps only when both cells next to the corner are free, otherwise enemies cut corners into walls
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.update()
	astar.fill_solid_region(astar.region, true)

	for cell in ground.get_used_cells():
		if tile_set_has_blocking && ground.get_cell_tile_data(cell).get_custom_data(BLOCKS_WALKING):
			continue
		walkable_cells.append(cell)
		painted_walkable[cell] = true
		astar.set_point_solid(cell, false)

	find_connected_areas()

#region Cells and positions

func is_walkable_cell(cell: Vector2i) -> bool:
	return astar.is_in_boundsv(cell) && !astar.is_point_solid(cell)

func is_walkable(global_point: Vector2) -> bool:
	return is_walkable_cell(cell_at(global_point))

func cell_at(global_point: Vector2) -> Vector2i:
	return ground.local_to_map(ground.to_local(global_point))

func cell_center(cell: Vector2i) -> Vector2:
	return ground.to_global(ground.map_to_local(cell))

## True if you can walk from one point to the other (both are walkable and in the same connected area).
func can_reach(from_point: Vector2, to_point: Vector2) -> bool:
	var from_cell = cell_at(from_point)
	var to_cell = cell_at(to_point)
	return area_of_cell.has(from_cell) && area_of_cell.has(to_cell) && area_of_cell[from_cell] == area_of_cell[to_cell]

#endregion

#region Pathfinding

## The way from one point to another as a list of points (cell centres) to walk through, without the
## cell you start in. Empty if there is no way, or if one of the points is inside a wall.
func find_path(from_point: Vector2, to_point: Vector2) -> PackedVector2Array:
	var path = PackedVector2Array()
	if !can_reach(from_point, to_point):
		return path
	var cells = astar.get_id_path(cell_at(from_point), cell_at(to_point))
	for i in range(1, cells.size()):
		path.append(cell_center(cells[i]))
	return path

#endregion

#region Doors

## Makes cells walls (blocked = true) or walkable again. Used by doors, so enemies don't try to find a
## way through a closed door and nothing spawns on the other side of it. (The door's own collision
## shape is what actually stops you, this is only for pathfinding.) Cells that were never painted
## stay walls.
func set_cells_blocked(cells: Array[Vector2i], blocked: bool):
	for cell in cells:
		if painted_walkable.has(cell):
			astar.set_point_solid(cell, blocked)
	# a closed door can split the map in two, so which cells are connected has to be found again
	area_of_cell.clear()
	find_connected_areas()

#endregion

#region Spawning

## A random walkable point between min_distance and max_distance from center, that you can walk to
## from center. Null if none was found in a few tries (in a narrow maze most random points are walls).
func random_point_near(center: Vector2, min_distance: float, max_distance: float, tries: int = 10):
	for attempt in tries:
		var offset = Vector2.from_angle(randf() * TAU) * randf_range(min_distance, max_distance)
		var cell = cell_at(center + offset)
		if is_walkable_cell(cell) && can_reach(center, cell_center(cell)):
			return cell_center(cell)
	return null

## Any random walkable point you can walk to from `reachable_from`. Null if none was found.
func random_point_anywhere(reachable_from: Vector2, tries: int = 10):
	if walkable_cells.is_empty():
		return null
	for attempt in tries:
		var point = cell_center(walkable_cells.pick_random())
		if can_reach(reachable_from, point):
			return point
	return null

#endregion

#region Walls

## The walls as rectangles in cells, in the Ground's own coordinates. A wall cell is a non-walkable cell
## that touches a walkable one, so the walls are a one cell thick border around everything you can walk on
## (also around water). Neighbouring wall cells are joined into bigger rectangles so there are fewer
## collision shapes.
func wall_rects() -> Array[Rect2i]:
	var wall_cells = {}
	for cell in walkable_cells:
		for direction in NEIGHBOURS_8:
			if !is_walkable_cell(cell + direction):
				wall_cells[cell + direction] = true

	var sorted_cells = wall_cells.keys()
	sorted_cells.sort_custom(func(a, b): return a.y < b.y || (a.y == b.y && a.x < b.x))

	# 1. wall cells next to each other in the same row become one row-high rectangle
	var rows: Array[Rect2i] = []
	for cell in sorted_cells:
		if !rows.is_empty() && rows[-1].position.y == cell.y && rows[-1].end.x == cell.x:
			# Rect2i is copied when you take it out of the array, so it has to be put back
			var longer = rows[-1]
			longer.size.x += 1
			rows[-1] = longer
		else:
			rows.append(Rect2i(cell, Vector2i.ONE))

	# 2. a row rectangle right below one with the same start and width is added onto that one
	var rects: Array[Rect2i] = []
	var rect_index_by_span = {}
	for row in rows:
		var span = Vector2i(row.position.x, row.size.x)
		var index = rect_index_by_span.get(span, -1)
		if index != -1 && rects[index].end.y == row.position.y:
			var taller = rects[index]
			taller.size.y += 1
			rects[index] = taller
		else:
			rect_index_by_span[span] = rects.size()
			rects.append(row)
	return rects

#endregion

## Flood fill: gives every walkable cell the number of the connected area it belongs to.
func find_connected_areas():
	var area = 0
	for start_cell in walkable_cells:
		# cells under a closed door are not walkable right now
		if area_of_cell.has(start_cell) || !is_walkable_cell(start_cell):
			continue
		area_of_cell[start_cell] = area
		var cells_to_visit = [start_cell]
		while !cells_to_visit.is_empty():
			var cell = cells_to_visit.pop_back()
			for direction in NEIGHBOURS_4:
				var next_cell = cell + direction
				if is_walkable_cell(next_cell) && !area_of_cell.has(next_cell):
					area_of_cell[next_cell] = area
					cells_to_visit.append(next_cell)
		area += 1
