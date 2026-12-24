class_name ArrowSpawner
extends MultiplayerSpawner

const ARROW_SCENE: PackedScene = preload("res://scenes/arrow/arrow.tscn")


func _ready() -> void:
	spawn_function = _create_arrow


# Вызывается только на сервере.
func shoot(shooter: Player, weapon: WeaponData, hit: Hit) -> void:
	var aim_direction := Vector2.from_angle(shooter.rotation)
	var arrow: Arrow = spawn({
		"position": shooter.position + aim_direction * Player.BODY_RADIUS,
		"rotation": shooter.rotation,
		"speed": weapon.arrow_speed,
		"distance": weapon.attack_range,
		"arrow_id": hit.arrow_id,
	})
	arrow.hit = hit
	arrow.shooter_rid = shooter.get_rid()


# Выполняется в каждом окне с одними и теми же данными от сервера.
func _create_arrow(data: Dictionary) -> Node:
	var arrow: Arrow = ARROW_SCENE.instantiate()
	arrow.position = data["position"]
	arrow.rotation = data["rotation"]
	arrow.speed = data["speed"]
	arrow.distance_left = data["distance"]
	arrow.color = Build.CATALOG.arrows[data["arrow_id"]].color
	return arrow
