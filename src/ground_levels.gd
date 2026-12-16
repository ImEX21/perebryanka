extends RefCounted

# Small offsets keep the visible surfaces aligned with the shared walking plane.
const STEP := 0.002
const WATER := STEP * 2
const MARKET := STEP * 3
const MARKET_ENTRANCE := STEP * 4
const PATH := STEP * 5
const SIDEWALK := STEP * 6
const LOCAL_ROAD := STEP * 7
const MAIN_ROAD := STEP * 8
const TRAM_BED := STEP * 9
const PAINT := STEP * 10

const CELL_SIZE := 20.0
var cells: Dictionary = {}

func add(ring: PackedVector2Array, height: float) -> void:
	var low := ring[0]
	var high := ring[0]
	for point in ring:
		low = low.min(point)
		high = high.max(point)
	var first := cell(low)
	var last := cell(high)
	var patch := [height, ring]
	for x in range(first.x, last.x + 1):
		for z in range(first.y, last.y + 1):
			var key := Vector2i(x, z)
			if not cells.has(key):
				cells[key] = []
			cells[key].append(patch)

func sample(point: Vector3) -> float:
	var flat := Vector2(point.x, point.z)
	var height := 0.0
	for patch in cells.get(cell(flat), []):
		if patch[0] > height and Geometry2D.is_point_in_polygon(flat, patch[1]):
			height = patch[0]
	return height

func cell(point: Vector2) -> Vector2i:
	return Vector2i(floori(point.x / CELL_SIZE), floori(point.y / CELL_SIZE))
