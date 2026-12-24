class_name Hit
extends RefCounted

# Одно попадание. Создается и используется только на сервере.
const NO_ARROW: int = -1

var damage: float = 0.0
# Во сколько раз больше урон по щиту.
var shield_factor: float = 1.0
# Откуда пришел удар: направление от цели к атакующему.
var direction: Vector2 = Vector2.ZERO
var attacker_id: int = 0
var attacker_team: int = 0
# Номер вида стрел в каталоге или NO_ARROW для ближнего боя.
var arrow_id: int = NO_ARROW
