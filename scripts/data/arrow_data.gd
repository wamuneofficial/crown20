class_name ArrowData
extends ItemData

## Сколько стрел в одной пачке.
@export var pack_size: int = 0
## Дополнительный урон за все время эффекта. 0 - стрела без эффекта.
@export var effect_damage: float = 0.0
## Длительность эффекта в секундах.
@export var effect_duration: float = 0.0
## Броня не уменьшает урон эффекта.
@export var effect_ignores_armor: bool = false
## Эффект пропадает в воде.
@export var is_extinguished_by_water: bool = false
## Цвет стрелы и значка эффекта.
@export var color: Color = Color.WHEAT
