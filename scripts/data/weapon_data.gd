class_name WeaponData
extends ItemData

# Как рисовать оружие в руках.
enum Look { DAGGER, SWORD, SPEAR, AXE, BOW, CROSSBOW }

@export var damage: float = 0.0
## Ближний бой: дальность удара в пикселях от центра персонажа.
## Стрелковое оружие: дальность полета стрелы.
@export var attack_range: float = 0.0
## Полная ширина удара в градусах. Только для ближнего боя.
@export var attack_angle: float = 0.0
## Пауза между атаками в секундах.
@export var cooldown: float = 0.0
## Во сколько раз больше урон по щиту.
@export var shield_factor: float = 1.0
## Включено у оружия, которое стреляет стрелами.
@export var is_ranged: bool = false
## Скорость стрелы в пикселях в секунду. Только для стрелкового оружия.
@export var arrow_speed: float = 0.0
## Форма оружия в руках.
@export var look: Look = Look.DAGGER
## Цвет оружия в руках: у кинжала и меча - клинка, у остальных - дерева.
@export var color: Color = Color.LIGHT_GRAY
