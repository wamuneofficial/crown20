extends Node2D

const PORT: int = 7777

@onready var map: Map = $Map
@onready var lobby: Lobby = $Lobby
@onready var battle: Battle = $Battle
@onready var build_screen: BuildScreen = $BuildScreen
@onready var lobby_screen: LobbyScreen = $LobbyScreen
@onready var esc_window: EscWindow = $EscWindow
@onready var sounds: Sounds = $Sounds
@onready var menu: CanvasLayer = $Menu
@onready var name_edit: LineEdit = $Menu/Box/NameEdit
@onready var host_button: Button = $Menu/Box/HostButton
@onready var address_edit: LineEdit = $Menu/Box/AddressEdit
@onready var password_edit: LineEdit = $Menu/Box/PasswordEdit
@onready var join_button: Button = $Menu/Box/JoinButton
@onready var status_label: Label = $Menu/Box/StatusLabel
@onready var volume_slider: HSlider = $Menu/Box/VolumeSlider
@onready var exit_button: Button = $Menu/Box/ExitButton


func _ready() -> void:
	name_edit.max_length = Lobby.MAX_NAME_LENGTH
	host_button.pressed.connect(_on_host_pressed)
	join_button.pressed.connect(_on_join_pressed)
	volume_slider.value_changed.connect(_on_volume_changed)
	exit_button.pressed.connect(get_tree().quit)

	# Эти сигналы приходят только клиенту.
	multiplayer.connected_to_server.connect(_open_lobby)
	multiplayer.connection_failed.connect(_return_to_menu.bind("Не удалось подключиться"))
	multiplayer.server_disconnected.connect(_return_to_menu.bind("Хост завершил игру"))
	# Соединение закрываем в конце кадра: нельзя делать это посреди обработки
	# его сообщения или пока персонажи еще не удалены.
	lobby.rejected.connect(_return_to_menu, CONNECT_DEFERRED)
	esc_window.leave_pressed.connect(_return_to_menu.bind(""), CONNECT_DEFERRED)
	lobby.changed.connect(_on_lobby_changed)

	battle.started.connect(_on_battle_started)
	battle.finished.connect(_on_battle_finished)


func _on_host_pressed() -> void:
	var peer := ENetMultiplayerPeer.new()
	# Хост занимает одно место, поэтому здесь есть одно лишнее: одиннадцатый
	# игрок получит ответ "Нет свободных мест", а не будет ждать впустую.
	var error: Error = peer.create_server(PORT, MatchSettings.MAX_PLAYERS)
	if error != OK:
		status_label.text = "Не удалось создать игру: порт %d занят" % PORT
		return
	multiplayer.multiplayer_peer = peer
	lobby.open_as_host(name_edit.text)
	_open_lobby()


func _on_join_pressed() -> void:
	var address: String = address_edit.text.strip_edges()
	if not address.is_valid_ip_address():
		status_label.text = "Неверный IP-адрес"
		return
	var peer := ENetMultiplayerPeer.new()
	var error: Error = peer.create_client(address, PORT)
	if error != OK:
		status_label.text = "Не удалось начать подключение"
		return
	lobby.local_name = name_edit.text
	lobby.local_password = password_edit.text
	multiplayer.multiplayer_peer = peer
	_set_buttons_disabled(true)
	status_label.text = "Подключение..."


# Ползунок от 0 до 100, звуковой шине нужно число от 0 до 1.
func _on_volume_changed(value: float) -> void:
	AudioServer.set_bus_volume_linear(0, value / 100.0)


func _open_lobby() -> void:
	menu.hide()
	build_screen.hide()
	lobby_screen.open()


# Выбранная карта сразу видна всем за окном лобби.
func _on_lobby_changed() -> void:
	map.load_map(lobby.map_id, lobby.mode == MatchSettings.Mode.CROWN)


func _on_battle_started() -> void:
	lobby_screen.hide()
	build_screen.set_rules(lobby.point_limit, lobby.banned_ids)
	build_screen.open()


func _on_battle_finished() -> void:
	sounds.play_everywhere(Sounds.Id.FINISH)
	_open_lobby()


func _return_to_menu(message: String) -> void:
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	battle.clear()
	build_screen.hide()
	lobby_screen.hide()
	esc_window.hide()
	_set_buttons_disabled(false)
	status_label.text = message
	menu.show()


func _set_buttons_disabled(disabled: bool) -> void:
	host_button.disabled = disabled
	join_button.disabled = disabled
