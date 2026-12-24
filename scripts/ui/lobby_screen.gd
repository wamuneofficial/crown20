class_name LobbyScreen
extends CanvasLayer

const BAN_COLUMNS: int = 2

var result_label := Label.new()
# Два столбца команд. В режиме "Каждый сам за себя" вместо них общий список.
var team_columns := HBoxContainer.new()
var team_labels: Array[Label] = []
var solo_label := Label.new()
var description_label := Label.new()
# Этот блок видит только хост.
var host_box := VBoxContainer.new()
var settings_box := VBoxContainer.new()
var status_label := Label.new()

@onready var map: Map = $"../Map"
@onready var lobby: Lobby = $"../Lobby"
@onready var battle: Battle = $"../Battle"
@onready var box: VBoxContainer = $Panel/Box


func _ready() -> void:
	hide()
	result_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(result_label)
	_create_teams()
	box.add_child(solo_label)
	description_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(description_label)
	_create_host_settings()
	box.add_child(host_box)
	box.add_child(status_label)
	lobby.changed.connect(_update_lobby)


func open() -> void:
	result_label.text = battle.result
	result_label.visible = not battle.result.is_empty()
	status_label.text = "" if multiplayer.is_server() else "Ждем, когда хост начнет матч"
	# Хост и так видит настройки, остальным нужно их описание.
	host_box.visible = multiplayer.is_server()
	description_label.visible = not multiplayer.is_server()
	_update_lobby()
	show()


func _create_teams() -> void:
	for team in Lobby.TEAM_NAMES.size():
		var column := VBoxContainer.new()
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var button := Button.new()
		button.text = "Вступить: %s" % Lobby.TEAM_NAMES[team]
		button.pressed.connect(lobby.request_team.bind(team))
		var label := Label.new()
		label.modulate = Lobby.PLAYER_COLORS[team].lightened(0.4)
		team_labels.append(label)
		column.add_child(button)
		column.add_child(label)
		team_columns.add_child(column)
	box.add_child(team_columns)


func _create_host_settings() -> void:
	settings_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 24)
	columns.add_child(settings_box)
	columns.add_child(_create_ban_list())
	host_box.add_child(columns)

	var address_label := Label.new()
	address_label.text = _get_local_addresses()
	_add_row("Ваш IP-адрес", address_label)

	var map_list := OptionButton.new()
	for map_data in map.maps:
		map_list.add_item(map_data.display_name)
	map_list.item_selected.connect(_on_map_selected)
	_add_row("Карта", map_list)

	var mode_list := OptionButton.new()
	for mode_name in MatchSettings.MODE_NAMES:
		mode_list.add_item(mode_name)
	mode_list.select(lobby.settings.mode)
	mode_list.item_selected.connect(_on_mode_selected)
	_add_row("Режим", mode_list)

	var limit_list := OptionButton.new()
	for limit in MatchSettings.POINT_LIMITS:
		limit_list.add_item(str(limit))
	limit_list.select(MatchSettings.POINT_LIMITS.find(lobby.settings.point_limit))
	limit_list.item_selected.connect(_on_limit_selected)
	_add_row("Лимит очков", limit_list)

	var minutes_box := _create_counter(1, 60, lobby.settings.minutes)
	minutes_box.value_changed.connect(_on_minutes_changed)
	_add_row("Время матча, минут", minutes_box)

	var players_box := _create_counter(2, MatchSettings.MAX_PLAYERS, lobby.settings.max_players)
	players_box.value_changed.connect(_on_max_players_changed)
	_add_row("Число игроков", players_box)

	var friendly_fire_box := CheckBox.new()
	friendly_fire_box.toggled.connect(_on_friendly_fire_toggled)
	_add_row("Огонь по своим", friendly_fire_box)

	var password_edit := LineEdit.new()
	password_edit.custom_minimum_size.x = 160.0
	password_edit.text_changed.connect(_on_password_changed)
	_add_row("Пароль", password_edit)

	var start_button := Button.new()
	start_button.text = "Начать матч"
	start_button.pressed.connect(_on_start_pressed)
	host_box.add_child(start_button)


# Адреса этого компьютера в локальной сети. Если сетей несколько,
# адресов тоже будет несколько.
func _get_local_addresses() -> String:
	var addresses: PackedStringArray = []
	for address in IP.get_local_addresses():
		var is_outer: bool = not address.begins_with("127.") and not address.begins_with("169.254.")
		if address.is_valid_ip_address() and not address.contains(":") and is_outer:
			addresses.append(address)
	return "\n".join(addresses) if not addresses.is_empty() else "нет сети"


func _create_ban_list() -> VBoxContainer:
	var ban_list := VBoxContainer.new()
	var title := Label.new()
	title.text = "Запретить предметы:"
	ban_list.add_child(title)
	var grid := GridContainer.new()
	grid.columns = BAN_COLUMNS
	var items: Array[ItemData] = Build.CATALOG.get_items()
	for id in items.size():
		var ban_box := CheckBox.new()
		ban_box.text = items[id].display_name
		ban_box.toggled.connect(_on_ban_toggled.bind(id))
		grid.add_child(ban_box)
	ban_list.add_child(grid)
	return ban_list


func _create_counter(min_value: int, max_value: int, value: int) -> SpinBox:
	var counter := SpinBox.new()
	counter.min_value = min_value
	counter.max_value = max_value
	counter.value = value
	return counter


func _add_row(text: String, control: Control) -> void:
	var label := Label.new()
	label.text = text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row := HBoxContainer.new()
	row.add_child(label)
	row.add_child(control)
	settings_box.add_child(row)


func _update_lobby() -> void:
	var is_solo: bool = lobby.mode == MatchSettings.Mode.SOLO
	team_columns.visible = not is_solo
	solo_label.visible = is_solo
	for team in team_labels.size():
		team_labels[team].text = _get_names([team])
	solo_label.text = _get_names([Lobby.BLUE, Lobby.RED])
	description_label.text = "Карта: %s. Режим: %s.\n%s" % [
		map.maps[lobby.map_id].display_name,
		MatchSettings.MODE_NAMES[lobby.mode],
		lobby.description,
	]


# Имена всех участников из этих команд.
func _get_names(teams: Array[int]) -> String:
	var lines: PackedStringArray = []
	for peer_id: int in lobby.members:
		var member: Dictionary = lobby.members[peer_id]
		if teams.has(member["team"]):
			var mark: String = " (вы)" if peer_id == multiplayer.get_unique_id() else ""
			lines.append(member["name"] + mark)
	return "\n".join(lines)


func _on_map_selected(index: int) -> void:
	lobby.settings.map_id = index
	lobby.refresh()


func _on_mode_selected(index: int) -> void:
	lobby.settings.mode = index as MatchSettings.Mode
	lobby.refresh()


func _on_limit_selected(index: int) -> void:
	lobby.settings.point_limit = MatchSettings.POINT_LIMITS[index]
	lobby.refresh()


func _on_minutes_changed(value: float) -> void:
	lobby.settings.minutes = int(value)
	lobby.refresh()


func _on_max_players_changed(value: float) -> void:
	lobby.settings.max_players = int(value)
	lobby.refresh()


func _on_friendly_fire_toggled(enabled: bool) -> void:
	lobby.settings.friendly_fire = enabled
	lobby.refresh()


func _on_password_changed(text: String) -> void:
	lobby.settings.password = text
	lobby.refresh()


func _on_ban_toggled(is_banned: bool, id: int) -> void:
	if is_banned:
		lobby.settings.banned_ids.append(id)
	else:
		lobby.settings.banned_ids.erase(id)
	lobby.refresh()


func _on_start_pressed() -> void:
	status_label.text = battle.start()
