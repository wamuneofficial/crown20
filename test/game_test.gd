extends SceneTree

# Проверяет правила боя и звуки без окна игры. Запуск:
# godot --headless --path . --script res://test/game_test.gd

const SWORD: int = 1
const BOW: int = 4
const START: Vector2 = Vector2(500, 1400)

var main: Node
var battle: Battle
var next_id: int = 200
# Звуки, которые прозвучали после прошлой проверки.
var heard: Array = []
var failed: int = 0


func _initialize() -> void:
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	_run()


func _run() -> void:
	await process_frame
	battle = main.battle
	main.sounds.child_entered_tree.connect(_on_sound_played)
	main.host_button.pressed.emit()
	battle.is_running = true
	battle.time_left = 999.0

	var attacker: Player = _add_player("Синий", Lobby.BLUE, START)
	var target: Player = _add_player("Красный", Lobby.RED, START + Vector2(60, 0))
	attacker.input_aim = Vector2.RIGHT
	target.input_aim = Vector2.LEFT
	await _wait(0.1)

	await _test_melee(attacker, target)
	await _test_shield(attacker, target)
	await _test_potion(attacker)
	await _test_arrow(attacker, target)
	await _test_smoke(attacker)
	await _test_death(target)
	await _test_crown(attacker)

	print("Проверка правил: ", "все прошло" if failed == 0 else "ошибок %d" % failed)
	quit(1 if failed > 0 else 0)


func _test_melee(attacker: Player, target: Player) -> void:
	await _attack(attacker)
	_check("меч отнимает здоровье", target.health, 100.0 - Build.CATALOG.weapons[SWORD].damage)
	_check("звук удара", _take_sounds(), [Sounds.Id.HIT])
	await _wait(1.0)


func _test_shield(attacker: Player, target: Player) -> void:
	var health: float = target.health
	target.input_block = true
	await _wait(0.1)
	await _attack(attacker)
	target.input_block = false
	_check("щит спасает здоровье", target.health, health)
	_check("щит теряет прочность", target.shield_durability < Build.CATALOG.shield.durability, true)
	_check("звук щита", _take_sounds(), [Sounds.Id.SHIELD])
	await _wait(1.0)


func _test_potion(player: Player) -> void:
	player.health = 20.0
	player.input_potion = true
	await _wait(0.1)
	player.input_potion = false
	_check("зелье лечит", player.health, minf(20.0 + Build.CATALOG.potion.heal, 100.0))
	_check("звук зелья", _take_sounds(), [Sounds.Id.POTION])


func _test_arrow(attacker: Player, target: Player) -> void:
	var health: float = target.health
	target.position = START + Vector2(200, 0)
	attacker.input_weapon = 1
	await _wait(0.5)
	await _attack(attacker)
	await _wait(0.5)
	_check("стрела отнимает здоровье", target.health, health - Build.CATALOG.weapons[BOW].damage)
	_check("звуки выстрела и попадания", _take_sounds(), [Sounds.Id.SHOT, Sounds.Id.HIT])


func _test_smoke(player: Player) -> void:
	player.input_aim = Vector2(0, -200)
	player.input_smoke = true
	await _wait(1.0)
	player.input_smoke = false
	_check("дым раскрылся", battle.smokes.get_child_count(), 1)
	_check("звук дыма", _take_sounds(), [Sounds.Id.SMOKE])


func _test_death(target: Player) -> void:
	target._lose_health(200.0, 0, Lobby.BLUE)
	await _wait(0.1)
	_check("игрок убит", target.is_dead, true)
	_check("звук смерти", _take_sounds(), [Sounds.Id.DEATH])
	await _wait(Player.RESPAWN_TIME)
	_check("игрок возродился", not target.is_dead and target.health == target.max_health, true)


# Две доставки короны заканчивают матч.
func _test_crown(player: Player) -> void:
	for i in Battle.DELIVERIES_TO_WIN:
		player.position = main.map.get_size() / 2.0
		await _wait(0.1)
		_check("корона взята", main.get_node("Crown").carrier_id, player.peer_id)
		player.position = main.map.get_throne_position(Lobby.BLUE)
		await _wait(0.1)
	_check("матч закончен", battle.result, "Победили синие, 2 : 0")
	_check("звук конца матча", _take_sounds().has(Sounds.Id.FINISH), true)
	_check("открыто лобби", main.lobby_screen.visible, true)


func _add_player(player_name: String, team: int, position: Vector2) -> Player:
	var build := Build.new()
	build.weapons = [SWORD, BOW]
	build.arrow_packs = [1, 0, 0]
	build.has_shield = true
	build.potions = 1
	build.smoke_bombs = 1
	next_id += 1
	main.lobby.members[next_id] = {"name": player_name, "team": team}
	battle._spawn_player(next_id, build)
	var player: Player = battle.players.get_node(str(next_id))
	player.position = position
	return player


func _attack(player: Player) -> void:
	player.input_attack = true
	await _wait(0.1)
	player.input_attack = false


func _on_sound_played(player: Node) -> void:
	heard.append(main.sounds.streams.find_key(player.stream))


func _take_sounds() -> Array:
	var ids: Array = heard
	heard = []
	return ids


func _wait(seconds: float) -> void:
	for i in ceili(seconds * Engine.physics_ticks_per_second):
		await physics_frame


func _check(text: String, value: Variant, expected: Variant) -> void:
	var is_right: bool = value == expected
	if value is float:
		is_right = is_equal_approx(value, expected)
	if is_right:
		print("верно: ", text)
	else:
		failed += 1
		printerr("ОШИБКА: %s: %s, а нужно %s" % [text, value, expected])
