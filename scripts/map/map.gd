class_name Map
extends Node2D

# Карта сменилась. Камере нужны новые границы.
signal loaded

const CELL_SIZE: float = 64.0
const FLOOR: String = "."
const WATER: String = "~"
const TEAM_SPAWNS: Array[String] = ["B", "R"]
# Стены лежат на отдельном слое столкновений, чтобы их можно было
# проверять отдельно от игроков.
const WALL_LAYER: int = 2
# Носильщик приносит корону в круг этого радиуса.
const THRONE_RADIUS: float = 64.0

const THRONE_COLOR: Color = Color.GOLD
# Знаки, сквозь которые нельзя пройти: камень, дерево, дом.
const BLOCKS: Array[String] = ["#", "T", "H"]

@export var maps: Array[MapData] = []

var map_data: MapData
var has_thrones: bool = false
var rows: PackedStringArray = []
var floor_points: PackedVector2Array = []
var walls: StaticBody2D
var picture: ArrayMesh


func _ready() -> void:
	load_map(0, false)


func load_map(id: int, show_thrones: bool) -> void:
	if map_data == maps[id] and has_thrones == show_thrones:
		return
	map_data = maps[id]
	has_thrones = show_thrones
	rows = map_data.layout.strip_edges().split("\n")
	floor_points = _find_points(FLOOR)
	if walls != null:
		walls.queue_free()
	_create_walls()
	picture = MapPainter.new().create_mesh(rows, map_data.floor_color)
	queue_redraw()
	loaded.emit()


func get_size() -> Vector2:
	return Vector2(rows[0].length(), rows.size()) * CELL_SIZE


func get_spawn_points(team: int) -> PackedVector2Array:
	return _find_points(TEAM_SPAWNS[team])


func get_random_floor_point() -> Vector2:
	return floor_points[randi_range(0, floor_points.size() - 1)]


# Трон стоит посередине точек появления своей команды.
func get_throne_position(team: int) -> Vector2:
	var points: PackedVector2Array = get_spawn_points(team)
	var sum: Vector2 = Vector2.ZERO
	for point in points:
		sum += point
	return sum / points.size()


func is_water(point: Vector2) -> bool:
	var cell := Vector2i(point / CELL_SIZE)
	return rows[cell.y][cell.x] == WATER


# Центры всех клеток с этим знаком.
func _find_points(mark: String) -> PackedVector2Array:
	var points: PackedVector2Array = []
	for y in rows.size():
		for x in rows[y].length():
			if rows[y][x] == mark:
				points.append((Vector2(x, y) + Vector2(0.5, 0.5)) * CELL_SIZE)
	return points


# Соседние блоки одной строки объединяются в одну длинную стену.
func _create_walls() -> void:
	walls = StaticBody2D.new()
	walls.collision_layer = WALL_LAYER
	for y in rows.size():
		var x: int = 0
		while x < rows[y].length():
			var start: int = x
			while x < rows[y].length() and BLOCKS.has(rows[y][x]):
				x += 1
			if x > start:
				_add_wall(Rect2(start, y, x - start, 1))
			x += 1
	add_child(walls)


func _add_wall(cells: Rect2) -> void:
	var shape := RectangleShape2D.new()
	shape.size = cells.size * CELL_SIZE
	var collision := CollisionShape2D.new()
	collision.shape = shape
	collision.position = cells.get_center() * CELL_SIZE
	walls.add_child(collision)


func _draw() -> void:
	draw_mesh(picture, null)
	if has_thrones:
		_draw_throne(Lobby.BLUE)
		_draw_throne(Lobby.RED)


# Ковер цвета команды, на нем кресло со спинкой и подлокотниками.
func _draw_throne(team: int) -> void:
	var center: Vector2 = get_throne_position(team)
	var color: Color = Lobby.PLAYER_COLORS[team]
	draw_circle(center, THRONE_RADIUS, Color(color, 0.35))
	draw_arc(center, THRONE_RADIUS, 0.0, TAU, 48, color, 4.0)
	draw_rect(Rect2(center - Vector2(22, 26), Vector2(44, 48)), THRONE_COLOR.darkened(0.5))
	draw_rect(Rect2(center - Vector2(20, 24), Vector2(40, 12)), THRONE_COLOR)
	draw_rect(Rect2(center - Vector2(20, 10), Vector2(7, 30)), THRONE_COLOR)
	draw_rect(Rect2(center - Vector2(-13, 10), Vector2(7, 30)), THRONE_COLOR)
	draw_rect(Rect2(center - Vector2(12, 11), Vector2(24, 29)), color.darkened(0.2))
	for x: float in [-16.0, 0.0, 16.0]:
		draw_circle(center + Vector2(x, -24), 4.0, THRONE_COLOR.lightened(0.4))
