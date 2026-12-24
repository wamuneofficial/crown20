class_name Arrow
extends Node2D

const LENGTH: float = 30.0
const SHAFT_COLOR: Color = Color("8b6b43")
const HEAD_COLOR: Color = Color("d5dae0")

# Эти значения есть у всех, поэтому полет стрелы виден в каждом окне.
var speed: float = 0.0
var distance_left: float = 0.0
var color: Color = Color.WHITE

# Эти значения нужны только серверу.
var hit: Hit
var shooter_rid: RID

@onready var sounds: Sounds = $"../../Sounds"


func _ready() -> void:
	sounds.play(Sounds.Id.SHOT, position)


func _physics_process(delta: float) -> void:
	var step: float = minf(speed * delta, distance_left)
	var next_position: Vector2 = position + Vector2.from_angle(rotation) * step

	# Попадания считает только сервер. Удаленная им стрела исчезнет у всех.
	if multiplayer.is_server():
		var target: Node2D = _find_target(next_position)
		if target != null:
			if target is Player:
				target.take_hit(hit)
			queue_free()
			return
		if distance_left <= 0.0:
			queue_free()
			return

	position = next_position
	distance_left -= step


# Луч от старого места стрелы к новому: быстрая стрела не проскочит цель.
func _find_target(next_position: Vector2) -> Node2D:
	var query := PhysicsRayQueryParameters2D.create(position, next_position)
	query.hit_from_inside = true
	query.exclude = [shooter_rid]
	var result: Dictionary = get_world_2d().direct_space_state.intersect_ray(query)
	return result.get("collider")


# Острие в точке попадания, оперение цвета стрелы.
func _draw() -> void:
	draw_line(Vector2(-LENGTH, 0), Vector2(-6, 0), SHAFT_COLOR, 2.0)
	draw_colored_polygon([Vector2(0, 0), Vector2(-9, -4), Vector2(-9, 4)], HEAD_COLOR)
	for side: float in [-1.0, 1.0]:
		draw_line(Vector2(-LENGTH + 8.0, 0), Vector2(-LENGTH, 4.0 * side), color, 3.0)
	draw_circle(Vector2(-10, 0), 2.5, color)
