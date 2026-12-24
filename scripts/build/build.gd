class_name Build
extends RefCounted

# Порядок частей брони в сборке.
enum ArmorPart { HELMET, CHEST, LEGS }

const CATALOG: ItemCatalog = preload("res://data/item_catalog.tres")
const NO_ARMOR: int = -1
const ARMOR_PART_COUNT: int = 3

# Номера оружия в каталоге. Порядок задает клавиши.
var weapons: PackedInt32Array = []
# Номера брони в каталоге: шлем, грудь, ноги. NO_ARMOR - части нет.
var armor: PackedInt32Array = [NO_ARMOR, NO_ARMOR, NO_ARMOR]
# Число пачек для каждого вида стрел из каталога.
var arrow_packs: PackedInt32Array = []
var has_shield: bool = false
var potions: int = 0
var smoke_bombs: int = 0


func get_cost() -> int:
	var counts: Dictionary[ItemData, int] = _get_counts()
	var cost: int = 0
	for item in counts:
		cost += item.cost * counts[item]
	return cost


# Пустая строка означает, что сборка допустима.
func get_error(point_limit: int, banned_ids: PackedInt32Array) -> String:
	if not _has_correct_values():
		return "Неверная сборка"
	if weapons.is_empty():
		return "Выберите хотя бы одно оружие"
	var items: Array[ItemData] = CATALOG.get_items()
	for item in _get_counts():
		if banned_ids.has(items.find(item)):
			return "Предмет запрещен: %s" % item.display_name
	var cost: int = get_cost()
	if cost > point_limit:
		return "Сборка стоит %d, а лимит %d" % [cost, point_limit]
	return ""


# Какие предметы взяты и сколько каждого.
func _get_counts() -> Dictionary[ItemData, int]:
	var counts: Dictionary[ItemData, int] = {}
	for id in weapons:
		counts[CATALOG.weapons[id]] = 1
	for id in armor:
		if id != NO_ARMOR:
			var part: ArmorData = CATALOG.armor[id]
			counts[part] = counts.get(part, 0) + 1
	for i in arrow_packs.size():
		if arrow_packs[i] > 0:
			counts[CATALOG.arrows[i]] = arrow_packs[i]
	if has_shield:
		counts[CATALOG.shield] = 1
	if potions > 0:
		counts[CATALOG.potion] = potions
	if smoke_bombs > 0:
		counts[CATALOG.smoke_bomb] = smoke_bombs
	return counts


# Измененный клиент может прислать что угодно, поэтому проверяем все числа.
func _has_correct_values() -> bool:
	if weapons.size() > CATALOG.weapons.size():
		return false
	if armor.size() != ARMOR_PART_COUNT or arrow_packs.size() != CATALOG.arrows.size():
		return false
	for id in weapons:
		if id < 0 or id >= CATALOG.weapons.size() or weapons.count(id) > 1:
			return false
	for id in armor:
		if id != NO_ARMOR and (id < 0 or id >= CATALOG.armor.size()):
			return false
	for count in arrow_packs:
		if count < 0:
			return false
	if potions < 0 or potions > CATALOG.potion.max_count:
		return false
	return smoke_bombs >= 0 and smoke_bombs <= CATALOG.smoke_bomb.max_count
