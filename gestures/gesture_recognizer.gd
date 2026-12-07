class_name GestureRecognizer
extends RefCounted

# Plain $1 style matching:
# resample -> normalize -> average point to point distance (lower = better).
# No rotation stuff on purpose, so an upside down triangle is NOT a triangle.

const NUM_POINTS: int = 32
## Templates with a rotation_tolerance_deg try the drawing turned in steps of this many degrees.
const ROTATION_STEP_DEG: float = 10.0

## Resamples a path into exactly N equidistant points to ensure fair comparisons
static func resample(points: Array[Vector2], n: int) -> Array[Vector2]:
	var local_points: Array[Vector2] = points.duplicate()
	if local_points.size() < 2:
		var padded: Array[Vector2] = []
		var base := local_points[0] if local_points.size() == 1 else Vector2.ZERO
		for i in range(n):
			padded.append(base)
		return padded

	var path_len := get_path_length(local_points)
	if path_len <= 0.0001:
		# Whole path sits in one spot (like a click with no movement),
		# skip so we don't divide by zero below
		var still_points: Array[Vector2] = []
		for i in range(n):
			still_points.append(local_points[0])
		return still_points

	var interval := path_len / (n - 1)
	var new_points: Array[Vector2] = [local_points[0]]
	var accumulated_dist := 0.0
	var i := 1

	while i < local_points.size():
		var pt1 := local_points[i - 1]
		var pt2 := local_points[i]
		var dist := pt1.distance_to(pt2)

		if dist > 0.0 and (accumulated_dist + dist) >= interval:
			var q := pt1.lerp(pt2, (interval - accumulated_dist) / dist)
			new_points.append(q)
			local_points.insert(i, q)
			accumulated_dist = 0.0
		else:
			accumulated_dist += dist
		i += 1

	while new_points.size() < n:
		new_points.append(local_points[-1])
	if new_points.size() > n:
		new_points = new_points.slice(0, n)

	return new_points

## Same as resample but treats the path as a loop: N points spread evenly
## around the whole thing, without the start point showing up twice.
## This is what lets closed shapes start from any point.
static func resample_closed(points: Array[Vector2], n: int) -> Array[Vector2]:
	if points.is_empty():
		return resample(points, n)
	var looped: Array[Vector2] = points.duplicate()
	looped.append(points[0])
	var result := resample(looped, n + 1)
	result.resize(n)
	return result

static func get_path_length(points: Array[Vector2]) -> float:
	var total_dist := 0.0
	for i in range(1, points.size()):
		total_dist += points[i - 1].distance_to(points[i])
	return total_dist

## Diagonal of the bounding box, used as a "how big is this drawing" number
static func get_bounding_box_diagonal(points: Array[Vector2]) -> float:
	if points.is_empty():
		return 0.0
	var min_x := points[0].x
	var max_x := points[0].x
	var min_y := points[0].y
	var max_y := points[0].y
	for p in points:
		min_x = min(min_x, p.x)
		max_x = max(max_x, p.x)
		min_y = min(min_y, p.y)
		max_y = max(max_y, p.y)
	return Vector2(max_x - min_x, max_y - min_y).length()

## When you close a loop (a star, a heart) you often go a little too far, past the point where
## you started. That overshoot would be matched as part of the shape and ruin the score.
## This cuts the drawing where it comes closest to its start point.
static func trim_closing_overshoot(points: Array[Vector2]) -> Array[Vector2]:
	var count := points.size()
	if count < 8:
		return points
	var start := points[0]
	var end_gap := start.distance_to(points[count - 1])
	var best_index := count - 1
	var best_gap := end_gap
	# only the last part of the drawing can be an overshoot
	for i in range(int(count * 0.6), count):
		var gap := start.distance_to(points[i])
		if gap < best_gap:
			best_gap = gap
			best_index = i
	# only cut if it really gets closer, not because of a tiny wobble
	if best_gap < end_gap * 0.8:
		return points.slice(0, best_index + 1)
	return points

## Turns the points around their own centre (radians).
static func rotate_points(points: Array[Vector2], angle: float) -> Array[Vector2]:
	var centre := Vector2.ZERO
	for p in points:
		centre += p
	centre /= points.size()
	var rotated: Array[Vector2] = []
	for p in points:
		rotated.append(centre + (p - centre).rotated(angle))
	return rotated

## Rotate (if needed), resample and normalize the drawing, ready to be compared.
static func prepare_drawing(points: Array[Vector2], closed: bool, angle: float) -> Array[Vector2]:
	var turned := points
	if angle != 0.0:
		turned = rotate_points(points, angle)
	if closed:
		return normalize_shape(resample_closed(turned, NUM_POINTS))
	return normalize_shape(resample(turned, NUM_POINTS))

## Centers on the centroid and scales so the longest side is 1.
## Uniform scale so lines/rectangles keep their proportions.
static func normalize_shape(points: Array[Vector2]) -> Array[Vector2]:
	if points.is_empty():
		return points

	var min_x := points[0].x
	var max_x := points[0].x
	var min_y := points[0].y
	var max_y := points[0].y

	for p in points:
		min_x = min(min_x, p.x)
		max_x = max(max_x, p.x)
		min_y = min(min_y, p.y)
		max_y = max(max_y, p.y)

	var max_side: float = maxf(max_x - min_x, max_y - min_y)
	if max_side == 0.0:
		max_side = 1.0

	var centroid := Vector2.ZERO
	for p in points:
		centroid += p
	centroid /= points.size()

	var normalized: Array[Vector2] = []
	for p in points:
		normalized.append((p - centroid) / max_side)

	return normalized

## Flips points horizontally around the centroid (0,0)
static func flip_horizontal(points: Array[Vector2]) -> Array[Vector2]:
	var flipped: Array[Vector2] = []
	for p in points:
		flipped.append(Vector2(-p.x, p.y))
	return flipped

## The actual $1 score: average distance between point i of a and point i of b.
## b_shift starts b from a different index (wraps around), for closed shapes.
## give_up_at bails early (returns INF) once it can't beat the best score anymore.
static func path_distance(a: Array[Vector2], b: Array[Vector2], b_shift: int = 0, give_up_at: float = INF) -> float:
	var n := a.size()
	var limit := give_up_at * n
	var total := 0.0
	for i in range(n):
		total += a[i].distance_to(b[(i + b_shift) % n])
		if total > limit:
			return INF
	return total / n

## Best score of the drawn shape against ONE template, trying every version
## the template allows (flipped, reversed, other start points).
## Returns INF if it can't get below give_up_at (makes the bad matches fast to throw away).
static func score_template(drawn: Array[Vector2], template: GestureTemplate, give_up_at: float = INF) -> float:
	var best := INF
	for variant in template.get_variants():
		# closed shapes can be started from any point on the loop
		var starts: int = variant.size() if template.is_closed_shape else 1
		for shift in range(starts):
			best = minf(best, path_distance(drawn, variant, shift, minf(best, give_up_at)))
	return best

## Does everything and returns a Dictionary, handy for debugging:
##   name    = the matched gesture, "" if nothing was close enough
##   closest = best guess even if it failed
##   score   = distance to that guess (0 = perfect, lower is better)
##   scores  = every template's score by name (gap-rejected ones are missing, hopeless ones are INF)
##
## Every template has its own limit (max_score, or score_threshold if it has none). The winner is
## the template that is closest to ITS OWN limit, and it has to be inside it to count.
## Templates that are only there to catch doodles (a circle or a square that no spell uses)
## are a good way to stop those from being matched as a spell.
static func recognize_scored(
	drawn_points: Array[Vector2],
	templates: Array[GestureTemplate],
	score_threshold: float = 0.2,
	closed_gap_tolerance: float = 0.35,
	min_diagonal_px: float = 0.0
) -> Dictionary:
	var result := {"name": "", "closest": "", "score": INF, "scores": {}}

	if drawn_points.size() < 4:
		return result

	var drawn_diagonal := get_bounding_box_diagonal(drawn_points)
	if drawn_diagonal <= 0.0001 or drawn_diagonal < min_diagonal_px:
		return result

	# For closed shapes a drawing that goes past its start is cut where the loop closes
	var closed_points := trim_closing_overshoot(drawn_points)

	# How far the end is from the start compared to the drawing size
	var endpoint_gap_ratio := closed_points[0].distance_to(closed_points[-1]) / drawn_diagonal

	# The prepared versions of the drawing, made once and shared between templates
	var prepared := {}
	var best_ratio := INF

	for template in templates:
		if template.points.size() != NUM_POINTS:
			template.optimize_template()

		# A half drawn loop shouldn't count as a finished closed shape
		if template.is_closed_shape and endpoint_gap_ratio > closed_gap_tolerance:
			continue

		var limit := template.max_score if template.max_score > 0.0 else score_threshold
		var score := INF

		# 0 steps = only the drawing as it is, more steps also try it turned a bit
		var steps := int(template.rotation_tolerance_deg / ROTATION_STEP_DEG)
		for step in range(-steps, steps + 1):
			var key := "%s_%d" % [template.is_closed_shape, step]
			if not prepared.has(key):
				var source := closed_points if template.is_closed_shape else drawn_points
				prepared[key] = prepare_drawing(source, template.is_closed_shape, deg_to_rad(step * ROTATION_STEP_DEG))
			var drawn: Array[Vector2] = prepared[key]
			# 1.5x the limit: far enough over it to still report a near miss, fast enough to be cheap
			score = minf(score, score_template(drawn, template, minf(score, limit * 1.5)))

		result["scores"][template.gesture_name] = score
		if score / limit < best_ratio:
			best_ratio = score / limit
			result["closest"] = template.gesture_name
			result["score"] = score

	if best_ratio <= 1.0:
		result["name"] = result["closest"]

	return result

## Just the name, "" if nothing matched
static func recognize(
	drawn_points: Array[Vector2],
	templates: Array[GestureTemplate],
	score_threshold: float = 0.2,
	closed_gap_tolerance: float = 0.35,
	min_diagonal_px: float = 0.0
) -> String:
	var result := recognize_scored(drawn_points, templates, score_threshold, closed_gap_tolerance, min_diagonal_px)
	return result["name"]
