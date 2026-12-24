class_name SmokeBomb
extends Node2D

const FLY_SPEED: float = 600.0
const BOMB_RADIUS: float = 6.0
const SMOKE_COLOR: Color = Color("9a9a9a")
const PUFF_COUNT: int = 12
const PUFF_RADIUS: float = 34.0

# Полет и облако каждое окно считает само, удаляет бомбу только сервер.
var target: Vector2 = Vector2.ZERO
var time_left: float = 0.0

@onready var sounds: Sounds = $"../../Sounds"


func _physics_process(delta: float) -> void:
	if position != target:
		position = position.move_toward(target, FLY_SPEED * delta)
		queue_redraw()
		if position == target:
			sounds.play(Sounds.Id.SMOKE, position)
		return

	time_left -= delta
	if time_left <= 0.0 and multiplayer.is_server():
		queue_free()


func _draw() -> void:
	if position == target:
		_draw_cloud()
	else:
		draw_circle(Vector2.ZERO, BOMB_RADIUS, Color.BLACK)
		draw_circle(Vector2(3, -5), 2.0, Color.ORANGE)


# Плотный круг закрывает обзор, клубы по краю не выходят за его радиус.
func _draw_cloud() -> void:
	var radius: float = Build.CATALOG.smoke_bomb.radius
	draw_circle(Vector2.ZERO, radius, SMOKE_COLOR.darkened(0.12))
	for i in PUFF_COUNT:
		var direction := Vector2.from_angle(TAU * i / PUFF_COUNT)
		var shade: Color = SMOKE_COLOR if i % 2 == 0 else SMOKE_COLOR.lightened(0.12)
		draw_circle(direction * (radius - PUFF_RADIUS), PUFF_RADIUS, shade)
		draw_circle(direction * radius * 0.4, PUFF_RADIUS, shade.lightened(0.08))
	draw_circle(Vector2.ZERO, PUFF_RADIUS, SMOKE_COLOR.lightened(0.2))
