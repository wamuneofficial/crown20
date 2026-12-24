class_name Lobby
extends Node

# Список игроков или настройки изменились.
signal changed
# Сервер не пустил этого клиента.
signal rejected(reason: String)

const BLUE: int = 0
const RED: int = 1
const TEAM_NAMES: Array[String] = ["Синие", "Красные"]
# В режиме "Каждый сам за себя" у каждого игрока своя команда с номером от 2.
const FIRST_SOLO_TEAM: int = 2
# Номер цвета - номер команды: синие, красные и десять одиночек.
const PLAYER_COLORS: Array[Color] = [
	Color.ROYAL_BLUE,
	Color.INDIAN_RED,
	Color.SEA_GREEN,
	Color.DARK_ORANGE,
	Color.MEDIUM_ORCHID,
	Color.TURQUOISE,
	Color.HOT_PINK,
	Color.YELLOW_GREEN,
	Color.STEEL_BLUE,
	Color.PERU,
	Color.LIGHT_CORAL,
	Color.KHAKI,
]
const MAX_NAME_LENGTH: int = 16

# Настройки хоста. На клиентах не используются.
var settings := MatchSettings.new()
# Во время матча менять команду нельзя. Нужно только серверу.
var is_locked: bool = false

# Эти значения сервер рассылает всем.
# Ключ - номер игрока в сети, значение - {"name": имя, "team": команда}.
var members: Dictionary = {}
var mode: MatchSettings.Mode = MatchSettings.Mode.CROWN
var map_id: int = 0
var point_limit: int = 0
var banned_ids: PackedInt32Array = []
var description: String = ""

# То, что клиент отправит серверу при входе.
var local_name: String = ""
var local_password: String = ""

@onready var api: SceneMultiplayer = multiplayer


func _ready() -> void:
	# Пока сервер не проверил пароль, клиент не получает никаких данных игры.
	api.auth_callback = _on_auth_received
	api.peer_authenticating.connect(_on_peer_authenticating)
	api.peer_authentication_failed.connect(_remove_member)
	api.peer_connected.connect(_on_peer_connected)
	api.peer_disconnected.connect(_remove_member)


func open_as_host(player_name: String) -> void:
	is_locked = false
	members = {1: {"name": _clean_name(player_name), "team": BLUE}}
	refresh()


func count_team(team: int) -> int:
	var count: int = 0
	for member: Dictionary in members.values():
		if member["team"] == team:
			count += 1
	return count


# Вызывается только на сервере после любого изменения.
func refresh() -> void:
	_receive_state.rpc(
		members,
		settings.mode,
		settings.map_id,
		settings.point_limit,
		settings.banned_ids,
		settings.get_description(),
	)


func request_team(team: int) -> void:
	_request_team.rpc_id(1, team)


@rpc("authority", "call_local", "reliable")
func _receive_state(
	new_members: Dictionary,
	new_mode: MatchSettings.Mode,
	new_map_id: int,
	new_point_limit: int,
	new_banned_ids: PackedInt32Array,
	new_description: String,
) -> void:
	members = new_members
	mode = new_mode
	map_id = new_map_id
	point_limit = new_point_limit
	banned_ids = new_banned_ids
	description = new_description
	changed.emit()


@rpc("any_peer", "call_local", "reliable")
func _request_team(team: int) -> void:
	var peer_id: int = multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or is_locked or not members.has(peer_id):
		return
	if team != BLUE and team != RED:
		return
	members[peer_id]["team"] = team
	refresh()


# Срабатывает и у клиента, и у сервера. Клиент представляется первым.
func _on_peer_authenticating(peer_id: int) -> void:
	if multiplayer.is_server():
		return
	api.send_auth(peer_id, var_to_bytes([local_name, local_password]))
	api.complete_auth(peer_id)


func _on_auth_received(peer_id: int, data: PackedByteArray) -> void:
	if not multiplayer.is_server():
		# Сервер пишет клиенту при входе только в одном случае: это отказ.
		rejected.emit(data.get_string_from_utf8())
		return

	var request: Variant = bytes_to_var(data)
	if not request is Array or request.size() != 2:
		return
	if not request[0] is String or not request[1] is String:
		return
	var error: String = _get_join_error(request[1])
	if not error.is_empty():
		# Клиент уйдет сам, а если нет - его отключит время ожидания входа.
		api.send_auth(peer_id, error.to_utf8_buffer())
		return
	var smaller_team: int = BLUE if count_team(BLUE) <= count_team(RED) else RED
	members[peer_id] = {"name": _clean_name(request[0]), "team": smaller_team}
	api.complete_auth(peer_id)


func _get_join_error(password: String) -> String:
	if password != settings.password:
		return "Неверный пароль"
	if members.size() >= settings.max_players:
		return "Нет свободных мест"
	return ""


func _on_peer_connected(_peer_id: int) -> void:
	if multiplayer.is_server():
		refresh()


func _remove_member(peer_id: int) -> void:
	if multiplayer.is_server() and members.erase(peer_id):
		refresh()


func _clean_name(player_name: String) -> String:
	var clean: String = player_name.strip_escapes().strip_edges().left(MAX_NAME_LENGTH)
	return clean if not clean.is_empty() else "Игрок"
