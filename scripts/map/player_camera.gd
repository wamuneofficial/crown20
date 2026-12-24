extends Camera2D

@onready var map: Map = $"../Map"
@onready var players: Node2D = $"../Players"


func _ready() -> void:
	map.loaded.connect(_on_map_loaded)
	_on_map_loaded()


func _process(_delta: float) -> void:
	var player: Player = players.get_node_or_null(str(multiplayer.get_unique_id()))
	if player != null:
		position = player.position


# Камера не выходит за край карты.
func _on_map_loaded() -> void:
	var map_size: Vector2 = map.get_size()
	limit_left = 0
	limit_top = 0
	limit_right = int(map_size.x)
	limit_bottom = int(map_size.y)
	position = map_size / 2.0
