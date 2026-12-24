class_name SmokeSpawner
extends MultiplayerSpawner


func _ready() -> void:
	spawn_function = _create_bomb


# Вызывается только на сервере.
func throw_bomb(from: Vector2, target: Vector2) -> void:
	spawn({"position": from, "target": target})


# Выполняется в каждом окне с одними и теми же данными от сервера.
func _create_bomb(data: Dictionary) -> Node:
	var bomb := SmokeBomb.new()
	bomb.position = data["position"]
	bomb.target = data["target"]
	bomb.time_left = Build.CATALOG.smoke_bomb.duration
	return bomb
