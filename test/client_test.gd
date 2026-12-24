extends SceneTree

# Второй игрок: входит в игру, которую создал crown20.exe, и проверяет,
# что видит действия хоста. Запуск:
# godot --headless --path . --script res://test/client_test.gd -- 192.168.0.5

const TIME_LIMIT: float = 40.0
const PLAYER_NAME: String = "Второй игрок"

var main: Node


func _initialize() -> void:
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	_run()


# По этим сообщениям windows_test.ps1 узнает, что пора нажимать дальше.
func _run() -> void:
	await process_frame
	var address: String = OS.get_cmdline_user_args()[0]
	main.name_edit.text = PLAYER_NAME
	main.address_edit.text = address
	main.join_button.pressed.emit()

	await _wait_for("ВОШЕЛ В ЛОББИ", func() -> bool: return main.lobby.members.size() == 2)
	await _wait_for("МАТЧ НАЧАЛСЯ", func() -> bool: return main.battle.is_running)

	var build := Build.new()
	build.weapons = [0]
	build.armor = [2, 2, 2]
	build.arrow_packs = [0, 0, 0]
	main.build_screen.build_submitted.emit(build)
	await _wait_for("ВИЖУ ДВУХ ПЕРСОНАЖЕЙ", func() -> bool: return main.battle.players.get_child_count() == 2)

	var host: Player = main.battle.players.get_node("1")
	var start: Vector2 = host.position
	await _wait_for("ХОСТ ИДЕТ", func() -> bool: return host.position.x > start.x + 50.0)
	await _wait_for("ХОСТ БЬЕТ", func() -> bool: return host.swing_left > 0.0)
	await _wait_for("ХОСТ ВЫШЕЛ", func() -> bool: return main.menu.visible)
	if main.status_label.text != "Хост завершил игру":
		_fail("в меню написано: " + main.status_label.text)
		return
	print("ВСЕ ПРОШЛО")
	quit()


func _wait_for(text: String, is_done: Callable) -> void:
	var end_time: int = Time.get_ticks_msec() + int(TIME_LIMIT * 1000.0)
	while not is_done.call():
		if Time.get_ticks_msec() > end_time:
			_fail("не дождался: %s. Меню: '%s'" % [text, main.status_label.text])
			# После выхода из игры ждать больше нечего.
			await create_timer(60.0).timeout
		await process_frame
	print(text)


func _fail(text: String) -> void:
	printerr("ОШИБКА: ", text)
	quit(1)
