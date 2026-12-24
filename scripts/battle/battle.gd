class_name Battle
extends Node

signal started
signal finished

const PLAYER_SCENE: PackedScene = preload("res://scenes/player/player.tscn")
# Место появления занято, если живой игрок ближе этого расстояния.
const SPAWN_FREE_RADIUS: float = 45.0
# Сколько случайных мест сравнить, чтобы найти самое далекое от игроков.
const SPAWN_TRIES: int = 30
const DELIVERIES_TO_WIN: int = 2

# Эти значения сервер рассылает всем.
var is_running: bool = false
var seconds_left: int = 0
# Командный бой: убийства. Корона: доставки.
var team_score: PackedInt32Array = [0, 0]
var result: String = ""

# Точное время, нужно только серверу.
var time_left: float = 0.0

@onready var lobby: Lobby = $"../Lobby"
@onready var map: Map = $"../Map"
@onready var players: Node2D = $"../Players"
@onready var arrows: Node2D = $"../Arrows"
@onready var arrow_spawner: ArrowSpawner = $"../ArrowSpawner"
@onready var crown: Crown = $"../Crown"
@onready var smokes: Node2D = $"../Smokes"
@onready var smoke_spawner: SmokeSpawner = $"../SmokeSpawner"
@onready var build_screen: BuildScreen = $"../BuildScreen"


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	build_screen.build_submitted.connect(_on_build_submitted)
	crown.delivered.connect(_on_crown_delivered)


func _physics_process(delta: float) -> void:
	if not is_running:
		return
	if multiplayer.is_server():
		_extinguish_players()
		_update_time(delta)
	else:
		_send_input()


func _extinguish_players() -> void:
	for player: Player in players.get_children():
		if map.is_water(player.position):
			player.extinguish()


func _update_time(delta: float) -> void:
	time_left -= delta
	if time_left <= 0.0:
		_finish()
	elif ceili(time_left) != seconds_left:
		seconds_left = ceili(time_left)
		_send_state()


func _send_input() -> void:
	var player: Player = players.get_node_or_null(str(multiplayer.get_unique_id()))
	if player != null:
		_receive_input.rpc_id(
			1,
			player.input_direction,
			player.input_aim,
			player.input_attack,
			player.input_block,
			player.input_weapon,
			player.input_arrow,
			player.input_potion,
			player.input_smoke,
		)


# Выполняется на сервере. Персонаж ищется по номеру отправителя,
# поэтому управлять чужим персонажем нельзя.
@rpc("any_peer", "call_remote", "unreliable_ordered")
func _receive_input(
	direction: Vector2,
	aim: Vector2,
	attack: bool,
	block: bool,
	weapon: int,
	arrow: int,
	potion: bool,
	smoke: bool,
) -> void:
	if not multiplayer.is_server():
		return
	var player: Player = players.get_node_or_null(str(multiplayer.get_remote_sender_id()))
	if player != null:
		player.set_remote_input(direction, aim, attack, block, weapon, arrow, potion, smoke)


# Вызывается только на сервере. Возвращает текст ошибки или пустую строку.
func start() -> String:
	if lobby.settings.mode == MatchSettings.Mode.SOLO:
		if lobby.members.size() < 2:
			return "Нужно хотя бы два игрока"
	elif lobby.count_team(Lobby.BLUE) == 0 or lobby.count_team(Lobby.RED) == 0:
		return "В каждой команде нужен хотя бы один игрок"
	if not lobby.settings.has_allowed_weapon():
		return "Нельзя запретить все оружие"
	lobby.is_locked = true
	time_left = lobby.settings.minutes * 60.0
	seconds_left = ceili(time_left)
	team_score = [0, 0]
	_receive_state.rpc(true, seconds_left, team_score, "")
	crown.return_to_center()
	return ""


# Вызывается в каждом окне при выходе из игры.
func clear() -> void:
	_remove_objects()
	is_running = false
	result = ""


func _remove_objects() -> void:
	for player in players.get_children():
		player.queue_free()
	for arrow in arrows.get_children():
		arrow.queue_free()
	for smoke in smokes.get_children():
		smoke.queue_free()


func _finish() -> void:
	var text: String = _get_solo_result() if lobby.settings.mode == MatchSettings.Mode.SOLO else _get_team_result()
	_remove_objects()
	lobby.is_locked = false
	_receive_state.rpc(false, 0, team_score, text)


func _get_team_result() -> String:
	var score: String = "%d : %d" % [team_score[Lobby.BLUE], team_score[Lobby.RED]]
	if team_score[Lobby.BLUE] > team_score[Lobby.RED]:
		return "Победили синие, " + score
	if team_score[Lobby.RED] > team_score[Lobby.BLUE]:
		return "Победили красные, " + score
	return "Ничья, " + score


func _get_solo_result() -> String:
	var best_kills: int = 0
	var best_names: PackedStringArray = []
	for player: Player in players.get_children():
		if player.kills > best_kills:
			best_kills = player.kills
			best_names.clear()
		if player.kills == best_kills:
			best_names.append(player.player_name)
	if best_names.size() == 1:
		return "Победитель: %s, убийств: %d" % [best_names[0], best_kills]
	return "Ничья: %s, убийств: %d" % [", ".join(best_names), best_kills]


func _send_state() -> void:
	_receive_state.rpc(is_running, seconds_left, team_score, result)


@rpc("authority", "call_local", "reliable")
func _receive_state(running: bool, seconds: int, kills: PackedInt32Array, new_result: String) -> void:
	var was_running: bool = is_running
	is_running = running
	seconds_left = seconds
	team_score = kills
	result = new_result
	if is_running and not was_running:
		started.emit()
	elif was_running and not is_running:
		finished.emit()


# Вошедший посреди матча сразу узнает время и счет.
func _on_peer_connected(peer_id: int) -> void:
	if multiplayer.is_server():
		_receive_state.rpc_id(peer_id, is_running, seconds_left, team_score, result)


func _on_peer_disconnected(peer_id: int) -> void:
	if not multiplayer.is_server():
		return
	var player: Node = players.get_node_or_null(str(peer_id))
	if player != null:
		player.queue_free()


func _on_build_submitted(build: Build) -> void:
	_request_build.rpc_id(
		1,
		build.weapons,
		build.armor,
		build.arrow_packs,
		build.has_shield,
		build.potions,
		build.smoke_bombs,
	)


# Выполняется на сервере, когда игрок нажал "Готово".
@rpc("any_peer", "call_local", "reliable")
func _request_build(
	weapons: PackedInt32Array,
	armor: PackedInt32Array,
	arrow_packs: PackedInt32Array,
	has_shield: bool,
	potions: int,
	smoke_bombs: int,
) -> void:
	var peer_id: int = multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or not is_running or not lobby.members.has(peer_id):
		return
	var build := Build.new()
	build.weapons = weapons
	build.armor = armor
	build.arrow_packs = arrow_packs
	build.has_shield = has_shield
	build.potions = potions
	build.smoke_bombs = smoke_bombs

	var player: Player = players.get_node_or_null(str(peer_id))
	var error: String = build.get_error(lobby.settings.point_limit, lobby.settings.banned_ids)
	if error.is_empty() and player != null and not player.is_dead:
		error = "Сборку можно сменить только после смерти"

	if error.is_empty():
		if player == null:
			_spawn_player(peer_id, build)
		else:
			player.next_build = build
	_answer_build.rpc_id(peer_id, error)


# Выполняется у того игрока, который прислал сборку.
@rpc("authority", "call_local", "reliable")
func _answer_build(error: String) -> void:
	build_screen.show_answer(error)


# Вызывается только на сервере. Клиентам персонажа создаст PlayerSpawner.
func _spawn_player(peer_id: int, build: Build) -> void:
	var member: Dictionary = lobby.members[peer_id]
	var player: Player = PLAYER_SCENE.instantiate()
	# Имя узла - номер игрока в сети: по нему видно, чей это персонаж.
	player.name = str(peer_id)
	player.player_name = member["name"]
	player.team = _find_solo_team() if lobby.settings.mode == MatchSettings.Mode.SOLO else member["team"]
	player.friendly_fire = lobby.settings.friendly_fire
	player.position = _find_spawn_point(player.team)
	player.equip(build)
	player.arrow_shot.connect(arrow_spawner.shoot)
	player.smoke_thrown.connect(smoke_spawner.throw_bomb)
	player.died.connect(_on_player_died)
	player.respawn_ready.connect(_on_player_respawn_ready)
	players.add_child(player)


# Наименьший свободный номер, у каждого одиночки он свой.
func _find_solo_team() -> int:
	var used_teams: Array[int] = []
	for player: Player in players.get_children():
		used_teams.append(player.team)
	var team: int = Lobby.FIRST_SOLO_TEAM
	while used_teams.has(team):
		team += 1
	return team


func _find_spawn_point(team: int) -> Vector2:
	if lobby.settings.mode == MatchSettings.Mode.SOLO:
		return _find_far_point()
	var points: PackedVector2Array = map.get_spawn_points(team)
	for point in points:
		if _get_distance_to_players(point) >= SPAWN_FREE_RADIUS:
			return point
	return points[0]


# Из нескольких случайных мест берем самое далекое от живых игроков.
func _find_far_point() -> Vector2:
	var best_point: Vector2 = map.get_random_floor_point()
	for i in SPAWN_TRIES:
		var point: Vector2 = map.get_random_floor_point()
		if _get_distance_to_players(point) > _get_distance_to_players(best_point):
			best_point = point
	return best_point


# Расстояние до ближайшего живого игрока.
func _get_distance_to_players(point: Vector2) -> float:
	var distance: float = INF
	for player: Player in players.get_children():
		if not player.is_dead:
			distance = minf(distance, player.position.distance_to(point))
	return distance


# Убийство своего не приносит очков ни игроку, ни команде.
func _on_player_died(victim: Player, attacker_id: int, attacker_team: int) -> void:
	if attacker_team == victim.team:
		return
	if lobby.settings.mode == MatchSettings.Mode.TEAM:
		team_score[attacker_team] += 1
	# Стрелявший мог уже выйти из игры, тогда очко получит только команда.
	var attacker: Player = players.get_node_or_null(str(attacker_id))
	if attacker != null:
		attacker.kills += 1
	_send_state()


func _on_crown_delivered(team: int) -> void:
	team_score[team] += 1
	if team_score[team] >= DELIVERIES_TO_WIN:
		_finish()
	else:
		crown.return_to_center()
		_send_state()


func _on_player_respawn_ready(player: Player) -> void:
	player.respawn(_find_spawn_point(player.team))
