class_name BuildScreen
extends CanvasLayer

signal build_submitted(build: Build)

const ARMOR_PART_NAMES: Array[String] = ["Шлем", "Грудь", "Ноги"]

var point_limit: int = 0
var was_dead: bool = false

# Предметы, которые можно взять один раз: оружие и щит.
var check_boxes: Dictionary[ItemData, CheckBox] = {}
# Предметы, которых можно взять несколько: стрелы, зелья, бомбы.
var counters: Dictionary[ItemData, SpinBox] = {}
# Списки брони: шлем, грудь, ноги.
var armor_lists: Array[OptionButton] = []

@onready var players: Node2D = $"../Players"
@onready var points_label: Label = $Panel/Box/PointsLabel
@onready var items: VBoxContainer = $Panel/Box/Items
@onready var ready_button: Button = $Panel/Box/ReadyButton
@onready var status_label: Label = $Panel/Box/StatusLabel


func _ready() -> void:
	hide()
	_create_items()
	ready_button.pressed.connect(_on_ready_pressed)


# После смерти экран открывается сам, при возрождении закрывается.
func _process(_delta: float) -> void:
	var player: Player = players.get_node_or_null(str(multiplayer.get_unique_id()))
	var is_dead: bool = player != null and player.is_dead
	if is_dead and not was_dead:
		open()
	elif was_dead and not is_dead:
		hide()
	was_dead = is_dead


# Вызывается в начале матча. Запрещенные предметы пропадают с экрана.
func set_rules(new_point_limit: int, banned_ids: PackedInt32Array) -> void:
	point_limit = new_point_limit
	var all_items: Array[ItemData] = Build.CATALOG.get_items()
	for id in all_items.size():
		var item: ItemData = all_items[id]
		var is_banned: bool = banned_ids.has(id)
		if item is ArmorData:
			_set_armor_banned(item, is_banned)
		elif check_boxes.has(item):
			check_boxes[item].get_parent().visible = not is_banned
			if is_banned:
				check_boxes[item].button_pressed = false
		else:
			counters[item].get_parent().visible = not is_banned
			if is_banned:
				counters[item].value = 0


func open() -> void:
	status_label.text = ""
	_update_points()
	show()


# Ответ сервера. Пустая строка означает, что сборка принята.
func show_answer(error: String) -> void:
	status_label.text = error
	if error.is_empty():
		hide()


# Строки создаются по каталогу: новый предмет появится здесь сам.
func _create_items() -> void:
	for weapon in Build.CATALOG.weapons:
		_add_check_box(weapon)
	_add_check_box(Build.CATALOG.shield)

	for part_name in ARMOR_PART_NAMES:
		var list := OptionButton.new()
		list.add_item("нет")
		for armor in Build.CATALOG.armor:
			list.add_item("%s (%d)" % [armor.display_name, armor.cost])
		list.item_selected.connect(_update_points.unbind(1))
		armor_lists.append(list)
		_add_row(part_name, list)

	for arrow in Build.CATALOG.arrows:
		_add_counter(arrow, "%s, пачка %d шт. (%d)" % [arrow.display_name, arrow.pack_size, arrow.cost])
	var potion: PotionData = Build.CATALOG.potion
	_add_counter(potion, "%s (%d)" % [potion.display_name, potion.cost], potion.max_count)
	var smoke_bomb: SmokeBombData = Build.CATALOG.smoke_bomb
	_add_counter(smoke_bomb, "%s (%d)" % [smoke_bomb.display_name, smoke_bomb.cost], smoke_bomb.max_count)


func _add_check_box(item: ItemData) -> void:
	var check_box := CheckBox.new()
	check_box.toggled.connect(_update_points.unbind(1))
	check_boxes[item] = check_box
	_add_row("%s (%d)" % [item.display_name, item.cost], check_box)


func _add_counter(item: ItemData, text: String, max_count: int = 99) -> void:
	var counter := SpinBox.new()
	counter.max_value = max_count
	counter.value_changed.connect(_update_points.unbind(1))
	counters[item] = counter
	_add_row(text, counter)


func _add_row(text: String, control: Control) -> void:
	var label := Label.new()
	label.text = text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row := HBoxContainer.new()
	row.add_child(label)
	row.add_child(control)
	items.add_child(row)


func _set_armor_banned(armor: ArmorData, is_banned: bool) -> void:
	# Нулевая строка списка - "нет", поэтому номер строки на 1 больше.
	var line: int = Build.CATALOG.armor.find(armor) + 1
	for list in armor_lists:
		list.set_item_disabled(line, is_banned)
		if is_banned and list.selected == line:
			list.select(0)


func _get_build() -> Build:
	var build := Build.new()
	for i in Build.CATALOG.weapons.size():
		if check_boxes[Build.CATALOG.weapons[i]].button_pressed:
			build.weapons.append(i)
	build.has_shield = check_boxes[Build.CATALOG.shield].button_pressed
	for i in armor_lists.size():
		build.armor[i] = armor_lists[i].selected - 1
	for arrow in Build.CATALOG.arrows:
		build.arrow_packs.append(int(counters[arrow].value))
	build.potions = int(counters[Build.CATALOG.potion].value)
	build.smoke_bombs = int(counters[Build.CATALOG.smoke_bomb].value)
	return build


# Это только подсказка игроку. Решает сервер, когда получит сборку.
func _update_points() -> void:
	var cost: int = _get_build().get_cost()
	points_label.text = "Очки: %d из %d" % [cost, point_limit]
	points_label.modulate = Color.RED if cost > point_limit else Color.WHITE


func _on_ready_pressed() -> void:
	build_submitted.emit(_get_build())
