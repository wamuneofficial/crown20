class_name Crown
extends Node2D

# Срабатывает только на сервере.
signal delivered(team: int)

const NO_CARRIER: int = 0
const PICKUP_RADIUS: float = 40.0
# Через сколько секунд брошенная корона вернется в центр.
const RETURN_TIME: float = 20.0
const SHAPE: PackedVector2Array = [
	Vector2(-14, 9),
	Vector2(-14, -9),
	Vector2(-7, -1),
	Vector2(0, -12),
	Vector2(7, -1),
	Vector2(14, -9),
	Vector2(14, 9),
]

# Номер носильщика в сети. Меняет только сервер и рассылает всем.
var carrier_id: int = NO_CARRIER
# Нужно только серверу.
var return_left: float = 0.0

@onready var map: Map = $"../Map"
@onready var players: Node2D = $"../Players"
@onready var lobby: Lobby = $"../Lobby"
@onready var battle: Battle = $"../Battle"
@onready var sounds: Sounds = $"../Sounds"


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)


func _process(_delta: float) -> void:
	visible = _is_active()
	var carrier: Player = get_carrier()
	if carrier != null:
		position = carrier.position


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server() or not _is_active():
		return
	if carrier_id == NO_CARRIER:
		_wait_for_player(delta)
	else:
		_follow_carrier()


# Игрок с короной или null, если ее никто не несет.
func get_carrier() -> Player:
	return players.get_node_or_null(str(carrier_id))


# Вызывается только на сервере.
func return_to_center() -> void:
	var carrier: Player = get_carrier()
	if carrier != null:
		carrier.is_carrying = false
	_receive_state.rpc(NO_CARRIER, map.get_size() / 2.0)


func _is_active() -> bool:
	return battle.is_running and lobby.mode == MatchSettings.Mode.CROWN


func _wait_for_player(delta: float) -> void:
	for player: Player in players.get_children():
		if not player.is_dead and player.position.distance_to(position) <= PICKUP_RADIUS:
			player.is_carrying = true
			_receive_state.rpc(player.peer_id, position)
			_play_sound.rpc()
			return

	return_left -= delta
	if return_left <= 0.0 and position != map.get_size() / 2.0:
		return_to_center()


func _follow_carrier() -> void:
	var carrier: Player = get_carrier()
	# Носильщик погиб или вышел из игры: корона остается на этом месте.
	if carrier == null or carrier.is_dead:
		return_left = RETURN_TIME
		_receive_state.rpc(NO_CARRIER, position)
		return
	position = carrier.position
	if position.distance_to(map.get_throne_position(carrier.team)) <= Map.THRONE_RADIUS:
		_play_sound.rpc()
		delivered.emit(carrier.team)


@rpc("authority", "call_local", "reliable")
func _receive_state(new_carrier_id: int, new_position: Vector2) -> void:
	carrier_id = new_carrier_id
	position = new_position


# Корону взяли или донесли до трона.
@rpc("authority", "call_local", "reliable")
func _play_sound() -> void:
	sounds.play(Sounds.Id.CROWN, position)


# Вошедший посреди матча сразу узнает, где корона.
func _on_peer_connected(peer_id: int) -> void:
	if multiplayer.is_server():
		_receive_state.rpc_id(peer_id, carrier_id, position)


func _draw() -> void:
	draw_colored_polygon(SHAPE, Color.GOLD)
	draw_polyline(SHAPE, Color.SADDLE_BROWN, 2.0)
	draw_line(SHAPE[0], SHAPE[-1], Color.SADDLE_BROWN, 2.0)
	for x: float in [-8.0, 0.0, 8.0]:
		draw_circle(Vector2(x, 4), 2.0, Color.CRIMSON)
