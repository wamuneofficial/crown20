class_name MatchSettings
extends RefCounted

enum Mode { CROWN, TEAM, SOLO }

const MODE_NAMES: Array[String] = ["Корона", "Командный бой", "Каждый сам за себя"]
const MAX_PLAYERS: int = 10
const POINT_LIMITS: Array[int] = [10, 20, 30]

var mode: Mode = Mode.CROWN
# Номер карты в списке узла Map.
var map_id: int = 0
var point_limit: int = 20
var minutes: int = 8
var max_players: int = MAX_PLAYERS
var friendly_fire: bool = false
# Номера запрещенных предметов из общего списка каталога.
var banned_ids: PackedInt32Array = []
# Пароль остается у хоста, клиентам он не отправляется.
var password: String = ""


func get_description() -> String:
	return "Лимит очков: %d. Матч: %d мин. Игроков: до %d.\nОгонь по своим: %s. Пароль: %s.\nЗапрещено: %s." % [
		point_limit,
		minutes,
		max_players,
		"да" if friendly_fire else "нет",
		"есть" if not password.is_empty() else "нет",
		_get_banned_names(),
	]


func has_allowed_weapon() -> bool:
	# Оружие стоит в общем списке первым, поэтому номера совпадают.
	for id in Build.CATALOG.weapons.size():
		if not banned_ids.has(id):
			return true
	return false


func _get_banned_names() -> String:
	if banned_ids.is_empty():
		return "ничего"
	var items: Array[ItemData] = Build.CATALOG.get_items()
	var names: PackedStringArray = []
	for id in banned_ids:
		names.append(items[id].display_name)
	return ", ".join(names)
