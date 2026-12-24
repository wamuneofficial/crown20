class_name ItemCatalog
extends Resource

# Все предметы игры. Номер предмета в своем списке передается по сети,
# поэтому у всех игроков должна быть одинаковая версия игры.
@export var weapons: Array[WeaponData] = []
@export var armor: Array[ArmorData] = []
@export var arrows: Array[ArrowData] = []
@export var shield: ShieldData
@export var potion: PotionData
@export var smoke_bomb: SmokeBombData


# Единый список для запрета предметов.
func get_items() -> Array[ItemData]:
	var items: Array[ItemData] = []
	items.append_array(weapons)
	items.append(shield)
	items.append_array(armor)
	items.append_array(arrows)
	items.append(potion)
	items.append(smoke_bomb)
	return items
