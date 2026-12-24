class_name PlayerView
extends Node2D

# Только рисует персонажа, все значения берет у узла Player.
# Персонаж смотрит вправо, поворот делает сам Player.

const SKIN_COLOR: Color = Color("e0ac7e")
const HAIR_COLOR: Color = Color("5a3a22")
const SHIRT_COLOR: Color = Color("cfc3a5")
const BOOT_COLOR: Color = Color("4a3a2a")
const STEEL_COLOR: Color = Color("d5dae0")
const STRING_COLOR: Color = Color("f0ead6")
const CLOAK_RADIUS: float = Player.BODY_RADIUS
# Рука с оружием справа от центра.
const HAND: Vector2 = Vector2(13, 9)
# Путь в пикселях, за который меняется шаг, и длина шага.
const STEP_PERIOD: float = 9.0
const STEP_LENGTH: float = 6.0
const HEALTH_BAR_SIZE: Vector2 = Vector2(40, 5)
const HEALTH_BAR_OFFSET: Vector2 = Vector2(-20, -34)
const EFFECT_ICON_RADIUS: float = 4.0
const NAME_OFFSET: Vector2 = Vector2(-80, -40)
const NAME_WIDTH: float = 160.0
const NAME_FONT_SIZE: int = 14
const CIRCLE_POINTS: int = 16

# Круг радиуса 1, общий для всех персонажей. Из него получаются овалы.
static var circle: PackedVector2Array = _create_circle()

var walked: float = 0.0
var last_position: Vector2 = Vector2.ZERO

@onready var player: Player = get_parent()


func _process(_delta: float) -> void:
	walked += last_position.distance_to(player.position)
	last_position = player.position
	queue_redraw()


func _draw() -> void:
	if player.is_dead:
		_draw_dead()
		return
	_draw_cloak()
	_draw_feet()
	if not player.is_blocking:
		_draw_weapon()
	_draw_chest()
	_draw_head()
	if player.is_blocking:
		_draw_shield()
	_draw_name_and_health()


# Плащ цвета команды. Белый ободок - свой персонаж.
func _draw_cloak() -> void:
	var color: Color = Lobby.PLAYER_COLORS[player.team]
	draw_circle(Vector2.ZERO, CLOAK_RADIUS, color.darkened(0.45))
	draw_circle(Vector2.ZERO, CLOAK_RADIUS - 2.0, color)
	if player.is_local:
		draw_arc(Vector2.ZERO, CLOAK_RADIUS, 0.0, TAU, 32, Color.WHITE, 2.0)


func _draw_feet() -> void:
	var step: float = sin(walked / STEP_PERIOD) * STEP_LENGTH
	var color: Color = _get_armor_color(Build.ArmorPart.LEGS, BOOT_COLOR)
	_draw_part(Vector2(9.0 + step, -7), Vector2(8, 4.5), color)
	_draw_part(Vector2(9.0 - step, 7), Vector2(8, 4.5), color)


func _draw_chest() -> void:
	var color: Color = _get_armor_color(Build.ArmorPart.CHEST, SHIRT_COLOR)
	_draw_part(Vector2(-1, 0), Vector2(8.5, 15), color)
	_draw_part(Vector2(-1, -11), Vector2(6, 5), color.lightened(0.12))
	_draw_part(Vector2(-1, 11), Vector2(6, 5), color.lightened(0.12))


func _draw_head() -> void:
	if player.armor_ids[Build.ArmorPart.HELMET] == Build.NO_ARMOR:
		_draw_part(Vector2(3, 0), Vector2(7.5, 7), SKIN_COLOR)
		_draw_ellipse(Vector2(0, 0), Vector2(7, 7.5), HAIR_COLOR)
		return
	# Шлем с гребнем и прорезью для глаз.
	var color: Color = _get_armor_color(Build.ArmorPart.HELMET, HAIR_COLOR)
	_draw_part(Vector2(1, 0), Vector2(8.5, 8), color)
	draw_line(Vector2(-7, 0), Vector2(4, 0), color.lightened(0.35), 2.5)
	draw_line(Vector2(6.5, -4), Vector2(6.5, 4), Color.BLACK, 2.0)


func _get_armor_color(part: Build.ArmorPart, default_color: Color) -> Color:
	var id: int = player.armor_ids[part]
	return default_color if id == Build.NO_ARMOR else Build.CATALOG.armor[id].color


# Щит закрывает весь угол, с которого он держит удар.
func _draw_shield() -> void:
	var half_angle: float = deg_to_rad(Build.CATALOG.shield.block_angle) / 2.0
	var color: Color = Lobby.PLAYER_COLORS[player.team].darkened(0.2)
	draw_arc(Vector2.ZERO, CLOAK_RADIUS + 6.0, -half_angle, half_angle, 20, STEEL_COLOR, 9.0)
	draw_arc(Vector2.ZERO, CLOAK_RADIUS + 6.0, -half_angle * 0.93, half_angle * 0.93, 20, color, 5.0)
	_draw_part(Vector2(CLOAK_RADIUS + 7.0, 0), Vector2(5, 5), STEEL_COLOR)


# Оружие смотрит вперед, а во время удара проходит весь сектор атаки.
func _draw_weapon() -> void:
	if player.weapon_index >= player.weapons.size():
		return
	var weapon: WeaponData = player.weapons[player.weapon_index]
	var angle: float = 0.0
	if player.swing_left > 0.0:
		var half_angle: float = deg_to_rad(weapon.attack_angle) / 2.0
		angle = lerpf(half_angle, -half_angle, player.swing_left / Player.SWING_TIME)
	draw_set_transform(HAND.rotated(angle), angle)

	# Длина от руки до конца удара.
	var length: float = weapon.attack_range - HAND.x
	match weapon.look:
		WeaponData.Look.DAGGER:
			_draw_blade(length, 3.0, weapon.color)
		WeaponData.Look.SWORD:
			_draw_blade(length, 4.5, weapon.color)
		WeaponData.Look.SPEAR:
			_draw_spear(length, weapon.color)
		WeaponData.Look.AXE:
			_draw_axe(length, weapon.color)
		WeaponData.Look.BOW:
			_draw_bow(weapon.color)
		WeaponData.Look.CROSSBOW:
			_draw_crossbow(weapon.color)
	_draw_part(Vector2.ZERO, Vector2(4, 4), SKIN_COLOR)
	draw_set_transform(Vector2.ZERO)


# Клинок с острием, рукоять и перекладина.
func _draw_blade(length: float, half_width: float, color: Color) -> void:
	draw_line(Vector2(-6, 0), Vector2(6, 0), HAIR_COLOR, 4.0)
	draw_colored_polygon([
		Vector2(6, -half_width),
		Vector2(length - 10.0, -half_width),
		Vector2(length, 0),
		Vector2(length - 10.0, half_width),
		Vector2(6, half_width),
	], color)
	draw_line(Vector2(8, 0), Vector2(length - 10.0, 0), color.darkened(0.3), 1.5)
	draw_line(Vector2(7, -half_width * 2.2), Vector2(7, half_width * 2.2), Color.DARK_GOLDENROD, 4.0)


func _draw_spear(length: float, color: Color) -> void:
	draw_line(Vector2(-24, 0), Vector2(length - 20.0, 0), color, 4.0)
	draw_colored_polygon([
		Vector2(length - 24.0, 0),
		Vector2(length - 16.0, -6),
		Vector2(length, 0),
		Vector2(length - 16.0, 6),
	], STEEL_COLOR)


func _draw_axe(length: float, color: Color) -> void:
	draw_line(Vector2(-10, 0), Vector2(length, 0), color.darkened(0.4), 5.0)
	draw_colored_polygon([
		Vector2(length - 16.0, 0),
		Vector2(length - 24.0, 18),
		Vector2(length - 10.0, 21),
		Vector2(length + 2.0, 16),
		Vector2(length - 5.0, 0),
	], STEEL_COLOR)
	draw_line(Vector2(length - 24.0, 18), Vector2(length - 10.0, 21), Color.WHITE, 2.0)
	draw_line(Vector2(length - 10.0, 21), Vector2(length + 2.0, 16), Color.WHITE, 2.0)


# Лук держат посередине, тетива ближе к телу.
func _draw_bow(color: Color) -> void:
	var top := Vector2(-4, -20)
	var bottom := Vector2(-4, 20)
	draw_line(top, bottom, STRING_COLOR, 1.0)
	draw_polyline([top, Vector2(4, -13), Vector2(8, 0), Vector2(4, 13), bottom], color, 4.0)
	draw_line(Vector2(-4, 0), Vector2(18, 0), STRING_COLOR, 2.0)


# Ложе вдоль выстрела, поперек него короткие плечи.
func _draw_crossbow(color: Color) -> void:
	draw_line(Vector2(-10, 0), Vector2(24, 0), color.lightened(0.15), 7.0)
	draw_line(Vector2(12, -16), Vector2(6, 0), STRING_COLOR, 1.0)
	draw_line(Vector2(12, 16), Vector2(6, 0), STRING_COLOR, 1.0)
	draw_polyline([Vector2(12, -17), Vector2(20, -9), Vector2(22, 0), Vector2(20, 9), Vector2(12, 17)], STEEL_COLOR, 4.0)
	draw_line(Vector2(6, 0), Vector2(26, 0), STRING_COLOR, 2.0)


# Убитый лежит, рядом с ним нет оружия, имени и полоски здоровья.
func _draw_dead() -> void:
	var color: Color = Lobby.PLAYER_COLORS[player.team].lerp(Color.DIM_GRAY, 0.7)
	_draw_part(Vector2(-14, -5), Vector2(9, 4), Color.DIM_GRAY)
	_draw_part(Vector2(-14, 6), Vector2(9, 4), Color.DIM_GRAY)
	_draw_part(Vector2(0, -13), Vector2(5, 8), Color.DIM_GRAY)
	_draw_part(Vector2(0, 13), Vector2(5, 8), Color.DIM_GRAY)
	_draw_part(Vector2(-2, 0), Vector2(13, 10), color)
	_draw_part(Vector2(15, 0), Vector2(7, 7), Color.GRAY)


func _draw_name_and_health() -> void:
	# Персонаж вращается за курсором, а имя и полоска должны оставаться ровными.
	draw_set_transform(Vector2.ZERO, -player.rotation)
	draw_rect(Rect2(HEALTH_BAR_OFFSET, HEALTH_BAR_SIZE).grow(1.0), Color.BLACK)
	var filled_size := Vector2(HEALTH_BAR_SIZE.x * player.health / player.max_health, HEALTH_BAR_SIZE.y)
	draw_rect(Rect2(HEALTH_BAR_OFFSET, filled_size), Color.LIME_GREEN)
	draw_string(ThemeDB.fallback_font, NAME_OFFSET, player.player_name, HORIZONTAL_ALIGNMENT_CENTER, NAME_WIDTH, NAME_FONT_SIZE)

	# Справа от полоски - цветной кружок на каждый эффект.
	for i in player.effect_ids.size():
		var icon_position := HEALTH_BAR_OFFSET + Vector2(HEALTH_BAR_SIZE.x + 8.0 + i * 10.0, HEALTH_BAR_SIZE.y / 2.0)
		draw_circle(icon_position, EFFECT_ICON_RADIUS, Build.CATALOG.arrows[player.effect_ids[i]].color)


# Овал с темным краем.
func _draw_part(center: Vector2, radii: Vector2, color: Color) -> void:
	_draw_ellipse(center, radii + Vector2(1.5, 1.5), color.darkened(0.55))
	_draw_ellipse(center, radii, color)


func _draw_ellipse(center: Vector2, radii: Vector2, color: Color) -> void:
	draw_colored_polygon(Transform2D(0.0, radii, 0.0, center) * circle, color)


static func _create_circle() -> PackedVector2Array:
	var points: PackedVector2Array = []
	for i in CIRCLE_POINTS:
		points.append(Vector2.from_angle(TAU * i / CIRCLE_POINTS))
	return points
