class_name MapPainter
extends RefCounted

# Собирает рисунок карты в одну сетку треугольников. Видеокарта рисует
# ее за один раз, поэтому узоры не замедляют игру на слабых компьютерах.

const CELL: float = Map.CELL_SIZE
const SIDES: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
const EDGE_WIDTH: float = 4.0
const SHADOW_COLOR: Color = Color(0, 0, 0, 0.28)
const SHADOW_SIZE: float = 10.0
const CIRCLE_POINTS: int = 14

const STONE_COLOR: Color = Color("6a665e")
const STONE_EDGE_COLOR: Color = Color("35322e")
const BRICK_SIZE: Vector2 = Vector2(32, 16)
const LEAF_COLOR: Color = Color("2d5a27")
const ROOF_COLOR: Color = Color("7d4a2a")
const ROOF_EDGE_COLOR: Color = Color("3f2413")
const ROOF_TILE_SIZE: Vector2 = Vector2(16, 16)
const WATER_COLOR: Color = Color("3a6ea5")
const SHORE_COLOR: Color = Color("c2b280")

var rows: PackedStringArray
var floor_color: Color
var vertices: PackedVector2Array = []
var colors: PackedColorArray = []
var indices: PackedInt32Array = []
# Одинаковое начало случайных чисел: узор во всех окнах один и тот же.
var random := RandomNumberGenerator.new()


func create_mesh(new_rows: PackedStringArray, new_floor_color: Color) -> ArrayMesh:
	rows = new_rows
	floor_color = new_floor_color
	random.seed = 1
	_add_rect(Rect2(Vector2.ZERO, Vector2(rows[0].length(), rows.size()) * CELL), floor_color)
	# Сначала вся земля с тенями, потом преграды поверх нее.
	_paint_cells(_paint_ground)
	_paint_cells(_paint_block)

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _paint_cells(paint: Callable) -> void:
	for y in rows.size():
		for x in rows[y].length():
			paint.call(Vector2i(x, y))


func _paint_ground(cell: Vector2i) -> void:
	if _get_mark(cell) == Map.WATER:
		_paint_water(cell)
	elif not _is_block(cell):
		_paint_floor(cell)
	# Преграда выше по карте бросает тень на эту клетку.
	if not _is_block(cell) and _is_block(cell + Vector2i.UP):
		_add_rect(Rect2(Vector2(cell) * CELL, Vector2(CELL, SHADOW_SIZE)), SHADOW_COLOR)


func _paint_block(cell: Vector2i) -> void:
	match _get_mark(cell):
		"#":
			_paint_stone(cell)
		"T":
			_paint_tree(cell)
		"H":
			_paint_roof(cell)


# Мелкие пятна, чтобы пол не был одноцветным.
func _paint_floor(cell: Vector2i) -> void:
	for i in 4:
		var size := Vector2(random.randf_range(3, 10), random.randf_range(2, 5))
		var point: Vector2 = _get_random_point(cell, size)
		var shade: Color = floor_color.lightened(0.07) if i % 2 == 0 else floor_color.darkened(0.09)
		_add_rect(Rect2(point, size), shade)


# Короткие волны, а у берега - полоска песка.
func _paint_water(cell: Vector2i) -> void:
	_add_rect(Rect2(Vector2(cell) * CELL, Vector2(CELL, CELL)), WATER_COLOR)
	for i in 3:
		var size := Vector2(random.randf_range(12, 26), 3)
		_add_rect(Rect2(_get_random_point(cell, size), size), WATER_COLOR.lightened(0.18))
	_add_edges(cell, SHORE_COLOR)


# Кирпичи. Оттенок зависит от места кирпича на карте, поэтому половинки
# одного кирпича в соседних клетках совпадают.
func _paint_stone(cell: Vector2i) -> void:
	var corner: Vector2 = Vector2(cell) * CELL
	_add_rect(Rect2(corner, Vector2(CELL, CELL)), STONE_EDGE_COLOR)
	var y: float = corner.y
	while y < corner.y + CELL:
		var row: int = int(y / BRICK_SIZE.y)
		var shift: float = BRICK_SIZE.x / 2.0 if row % 2 == 1 else 0.0
		var x: float = corner.x - shift
		while x < corner.x + CELL:
			var left: float = maxf(x + 1.0, corner.x)
			var right: float = minf(x + BRICK_SIZE.x - 1.0, corner.x + CELL)
			var shade: float = (hash(Vector2i(int(x), row)) % 5) * 0.05
			_add_rect(Rect2(left, y + 1.0, right - left, BRICK_SIZE.y - 2.0), STONE_COLOR.darkened(shade))
			x += BRICK_SIZE.x
		y += BRICK_SIZE.y
	_add_edges(cell, STONE_EDGE_COLOR)


# Крона из кругов. Она закрывает всю клетку, как и сама преграда.
func _paint_tree(cell: Vector2i) -> void:
	var center: Vector2 = (Vector2(cell) + Vector2(0.5, 0.5)) * CELL
	_add_circle(center, 31.0, LEAF_COLOR.darkened(0.45))
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		_add_circle(center + corner * 14.0, 18.0, LEAF_COLOR.darkened(0.45))
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		_add_circle(center + corner * 13.0, 15.0, LEAF_COLOR.darkened(random.randf_range(0.0, 0.2)))
	_add_circle(center, 18.0, LEAF_COLOR.lightened(0.08))
	for i in 4:
		var offset := Vector2(random.randf_range(-18, 12), random.randf_range(-20, 8))
		_add_circle(center + offset, random.randf_range(4, 7), LEAF_COLOR.lightened(0.2))


# Черепица. Дальний скат крыши светлее ближнего, между ними конек.
func _paint_roof(cell: Vector2i) -> void:
	var corner: Vector2 = Vector2(cell) * CELL
	var rows_above: int = _count_same(cell, Vector2i.UP)
	var house_height: float = (rows_above + 1 + _count_same(cell, Vector2i.DOWN)) * CELL
	var y: float = 0.0
	while y < CELL:
		var depth: float = rows_above * CELL + y
		var is_far_side: bool = depth < house_height / 2.0
		var color: Color = ROOF_COLOR.lightened(0.1) if is_far_side else ROOF_COLOR.darkened(0.12)
		_add_rect(Rect2(corner.x, corner.y + y, CELL, ROOF_TILE_SIZE.y), color)
		_add_rect(Rect2(corner.x, corner.y + y + ROOF_TILE_SIZE.y - 3.0, CELL, 3.0), color.darkened(0.3))
		var x: float = ROOF_TILE_SIZE.x / 2.0 if int(y / ROOF_TILE_SIZE.y) % 2 == 1 else 0.0
		while x < CELL:
			_add_rect(Rect2(corner.x + x, corner.y + y, 2.0, ROOF_TILE_SIZE.y), color.darkened(0.3))
			x += ROOF_TILE_SIZE.x
		if is_equal_approx(depth, house_height / 2.0):
			_add_rect(Rect2(corner.x, corner.y + y - 3.0, CELL, 6.0), ROOF_COLOR.lightened(0.3))
		y += ROOF_TILE_SIZE.y
	_add_edges(cell, ROOF_EDGE_COLOR)


# Сколько таких же клеток подряд идет в эту сторону.
func _count_same(cell: Vector2i, side: Vector2i) -> int:
	var count: int = 0
	while _get_mark(cell + side * (count + 1)) == _get_mark(cell):
		count += 1
	return count


# Полоски по тем сторонам клетки, где начинается что-то другое.
func _add_edges(cell: Vector2i, color: Color) -> void:
	var corner: Vector2 = Vector2(cell) * CELL
	for side in SIDES:
		var neighbor: String = _get_mark(cell + side)
		if neighbor.is_empty() or neighbor == _get_mark(cell):
			continue
		var strip := Rect2(corner, Vector2(CELL, EDGE_WIDTH) if side.x == 0 else Vector2(EDGE_WIDTH, CELL))
		if side == Vector2i.DOWN:
			strip.position.y += CELL - EDGE_WIDTH
		elif side == Vector2i.RIGHT:
			strip.position.x += CELL - EDGE_WIDTH
		_add_rect(strip, color)


# Знак клетки или пустая строка за краем карты.
func _get_mark(cell: Vector2i) -> String:
	if cell.y < 0 or cell.y >= rows.size() or cell.x < 0 or cell.x >= rows[cell.y].length():
		return ""
	return rows[cell.y][cell.x]


func _is_block(cell: Vector2i) -> bool:
	return Map.BLOCKS.has(_get_mark(cell))


func _get_random_point(cell: Vector2i, size: Vector2) -> Vector2:
	return Vector2(cell) * CELL + Vector2(
		random.randf_range(0.0, CELL - size.x),
		random.randf_range(0.0, CELL - size.y),
	)


func _add_rect(rect: Rect2, color: Color) -> void:
	_add_shape([
		rect.position,
		Vector2(rect.end.x, rect.position.y),
		rect.end,
		Vector2(rect.position.x, rect.end.y),
	], color)


func _add_circle(center: Vector2, radius: float, color: Color) -> void:
	var points: PackedVector2Array = []
	for i in CIRCLE_POINTS:
		points.append(center + Vector2.from_angle(TAU * i / CIRCLE_POINTS) * radius)
	_add_shape(points, color)


# Выпуклая фигура делится на треугольники с общей первой точкой.
func _add_shape(points: PackedVector2Array, color: Color) -> void:
	var first: int = vertices.size()
	for i in points.size():
		vertices.append(points[i])
		colors.append(color)
		if i >= 2:
			indices.append_array([first, first + i - 1, first + i])
