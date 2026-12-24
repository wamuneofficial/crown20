class_name ArmorData
extends ItemData

# Все значения - за одну часть: шлем, грудь или ноги.
## Защита в процентах.
@export var protection: float = 0.0
## Изменение скорости в процентах. Для замедления число отрицательное.
@export var speed_change: float = 0.0
## Цвет этой брони на персонаже.
@export var color: Color = Color.WHITE
