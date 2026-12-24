class_name Player
extends CharacterBody2D

# Эти сигналы срабатывают только на сервере, их обрабатывает battle.gd.
signal arrow_shot(shooter: Player, weapon: WeaponData, hit: Hit)
signal smoke_thrown(from: Vector2, target: Vector2)
signal died(victim: Player, attacker_id: int, attacker_team: int)
signal respawn_ready(player: Player)

const PLAYER_LAYER: int = 1
const BODY_RADIUS: float = 20.0
const SWING_TIME: float = 0.15
const RESPAWN_TIME: float = 5.0
# Пауза после смены оружия, иначе можно было бы бить всем оружием сразу.
const WEAPON_SWITCH_TIME: float = 0.3
# Носильщик короны на 30% медленнее.
const CARRY_SPEED_FACTOR: float = 0.7
# Меньшее здоровье считается нулем: дробные числа складываются неточно.
const MIN_HEALTH: float = 0.01

@export var move_speed: float = 250.0
@export var max_health: float = 100.0

# Номер игрока в сети. Хост всегда 1.
var peer_id: int = 0
# true только для своего персонажа в этом окне игры.
var is_local: bool = false

# Эти значения меняет только сервер, клиенты получают их
# через MultiplayerSynchronizer.
var player_name: String = ""
var team: int = 0
var health: float = 0.0
var is_dead: bool = false
var kills: int = 0
var deaths: int = 0
var weapon_index: int = 0
# Сколько осталось стрел каждого вида из каталога.
var arrow_counts: PackedInt32Array = []
var potions_left: int = 0
var smoke_bombs_left: int = 0
# 0, если щита нет или он сломан.
var shield_durability: float = 0.0
var is_blocking: bool = false
# Номера видов стрел, эффект которых сейчас действует.
var effect_ids: PackedInt32Array = []
# Номера надетой брони в каталоге. Нужны, чтобы броню видели все.
var armor_ids: PackedInt32Array = [Build.NO_ARMOR, Build.NO_ARMOR, Build.NO_ARMOR]
# Номера оружия в каталоге. По ним каждое окно само находит предметы.
var weapon_ids: PackedInt32Array = []:
	set(value):
		weapon_ids = value
		weapons.clear()
		for id in weapon_ids:
			weapons.append(Build.CATALOG.weapons[id])
		input_weapon = 0

# Оружие по порядку клавиш: первое на клавише 1, второе на клавише 2.
var weapons: Array[WeaponData] = []

# Эти значения нужны только серверу.
var friendly_fire: bool = false
# Включает и выключает crown.gd.
var is_carrying: bool = false
var respawn_left: float = 0.0
var build: Build
# Сборка, выбранная после смерти. Начнет действовать при возрождении.
var next_build: Build
# Сколько секунд осталось до следующей атаки каждым оружием.
var cooldowns: PackedFloat32Array = []
var switch_left: float = 0.0
# Ключ - номер вида стрел, значение - оставшееся время и кто попал.
var effects: Dictionary[int, Dictionary] = {}
# Одно нажатие клавиши тратит только один предмет.
var was_potion_pressed: bool = false
var was_smoke_pressed: bool = false

# Ввод игрока. battle.gd отправляет серверу только эти значения.
var input_direction: Vector2 = Vector2.ZERO
# Вектор от персонажа к курсору.
var input_aim: Vector2 = Vector2.RIGHT
var input_attack: bool = false
var input_block: bool = false
var input_weapon: int = 0
var input_arrow: int = 0
var input_potion: bool = false
var input_smoke: bool = false

var swing_left: float = 0.0

@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var sounds: Sounds = $"../../Sounds"
@onready var esc_window: EscWindow = $"../../EscWindow"


func _ready() -> void:
	# Режим для вида сверху: нет пола и гравитации.
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	# Скользить вдоль стены при любом угле, чтобы не застревать на углах.
	wall_min_slide_angle = 0.0
	# Персонаж упирается и в других игроков, и в стены.
	collision_layer = PLAYER_LAYER
	collision_mask = PLAYER_LAYER | Map.WALL_LAYER
	peer_id = str(name).to_int()
	is_local = peer_id == multiplayer.get_unique_id()
	if multiplayer.is_server():
		health = max_health


# Вызывается только на сервере, сборка уже проверена.
func equip(new_build: Build) -> void:
	build = new_build
	weapon_ids = build.weapons
	armor_ids = build.armor
	_refill_items()


# Зелье и бомба идут на клавишах сразу после оружия.
func get_potion_key() -> int:
	return weapons.size() + 1


func get_smoke_key() -> int:
	return weapons.size() + 2


func _physics_process(delta: float) -> void:
	if is_local:
		_read_input()

	# Движение, удары и возрождение считает только сервер.
	if not multiplayer.is_server():
		return
	if is_dead:
		respawn_left -= delta
		if respawn_left <= 0.0:
			respawn_ready.emit(self)
		return
	_update_cooldowns(delta)
	_update_effects(delta)
	# Эффект мог убить персонажа строчкой выше.
	if not is_dead:
		_apply_input()


func _process(delta: float) -> void:
	swing_left = maxf(swing_left - delta, 0.0)


func _read_input() -> void:
	# Пока открыто окно Esc, персонаж стоит: нажатия относятся к окну.
	if esc_window.visible:
		input_direction = Vector2.ZERO
		input_attack = false
		input_block = false
		input_potion = false
		input_smoke = false
		return
	input_direction = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	input_aim = get_global_mouse_position() - global_position
	input_attack = Input.is_action_pressed("attack")
	input_block = Input.is_action_pressed("block")
	input_potion = Input.is_action_pressed("item_%d" % get_potion_key())
	input_smoke = Input.is_action_pressed("item_%d" % get_smoke_key())

	for i in weapons.size():
		if Input.is_action_just_pressed("item_%d" % (i + 1)):
			# Повторное нажатие клавиши лука или арбалета меняет вид стрел.
			if i == input_weapon and weapons[i].is_ranged:
				_select_next_arrow()
			input_weapon = i
	# Стрелы этого вида кончились или их не было в сборке.
	if arrow_counts[input_arrow] == 0:
		_select_next_arrow()


# Следующий по кругу вид стрел, который еще остался.
func _select_next_arrow() -> void:
	for step in range(1, arrow_counts.size()):
		var next: int = (input_arrow + step) % arrow_counts.size()
		if arrow_counts[next] > 0:
			input_arrow = next
			return


# Вызывается только на сервере, когда клиент прислал свой ввод.
func set_remote_input(
	direction: Vector2,
	aim: Vector2,
	attack: bool,
	block: bool,
	weapon: int,
	arrow: int,
	potion: bool,
	smoke: bool,
) -> void:
	if not direction.is_finite() or not aim.is_finite():
		return
	# Длина не больше 1, иначе измененный клиент мог бы бегать быстрее.
	input_direction = direction.limit_length(1.0)
	input_aim = aim
	input_attack = attack
	input_block = block
	if weapon >= 0 and weapon < weapons.size():
		input_weapon = weapon
	if arrow >= 0 and arrow < arrow_counts.size():
		input_arrow = arrow
	input_potion = potion
	input_smoke = smoke


func _apply_input() -> void:
	velocity = input_direction * move_speed * _get_speed_factor()
	move_and_slide()
	rotation = input_aim.angle()

	if input_weapon != weapon_index:
		weapon_index = input_weapon
		switch_left = WEAPON_SWITCH_TIME
	is_blocking = input_block and shield_durability > 0.0

	if input_potion and not was_potion_pressed:
		_drink_potion()
	was_potion_pressed = input_potion
	if input_smoke and not was_smoke_pressed:
		_throw_smoke()
	was_smoke_pressed = input_smoke

	if input_attack and _can_attack():
		_attack()


# С поднятым щитом и с короной атаковать нельзя.
func _can_attack() -> bool:
	if is_blocking or is_carrying:
		return false
	return switch_left <= 0.0 and cooldowns[weapon_index] <= 0.0


func _update_cooldowns(delta: float) -> void:
	switch_left = maxf(switch_left - delta, 0.0)
	for i in cooldowns.size():
		cooldowns[i] = maxf(cooldowns[i] - delta, 0.0)


func _attack() -> void:
	var weapon: WeaponData = weapons[weapon_index]
	if weapon.is_ranged:
		if arrow_counts[input_arrow] <= 0:
			return
		_shoot(weapon)
	else:
		_play_swing.rpc()
		_hit_with_melee(weapon)
	cooldowns[weapon_index] = weapon.cooldown


func _shoot(weapon: WeaponData) -> void:
	# Новый массив, а не правка старого: так синхронизация заметит изменение.
	var new_counts: PackedInt32Array = arrow_counts.duplicate()
	new_counts[input_arrow] -= 1
	arrow_counts = new_counts

	var hit: Hit = _create_hit(weapon)
	hit.arrow_id = input_arrow
	hit.direction = -Vector2.from_angle(rotation)
	arrow_shot.emit(self, weapon, hit)


func _hit_with_melee(weapon: WeaponData) -> void:
	# Ищем всех игроков в круге радиусом с дальность оружия.
	var circle := CircleShape2D.new()
	circle.radius = weapon.attack_range
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = circle
	query.transform = Transform2D(0.0, global_position)
	query.collision_mask = PLAYER_LAYER
	query.exclude = [get_rid()]
	var results: Array[Dictionary] = get_world_2d().direct_space_state.intersect_shape(query)

	# Из найденных бьем только тех, кто попал в сектор перед персонажем.
	var aim_direction := Vector2.from_angle(rotation)
	var half_angle: float = deg_to_rad(weapon.attack_angle) / 2.0
	for result in results:
		var target: Player = result["collider"]
		var to_target: Vector2 = target.global_position - global_position
		if absf(aim_direction.angle_to(to_target)) > half_angle:
			continue
		if _is_behind_wall(target):
			continue
		var hit: Hit = _create_hit(weapon)
		hit.direction = -to_target
		target.take_hit(hit)


func _create_hit(weapon: WeaponData) -> Hit:
	var hit := Hit.new()
	hit.damage = weapon.damage
	hit.shield_factor = weapon.shield_factor
	hit.attacker_id = peer_id
	hit.attacker_team = team
	return hit


func _is_behind_wall(target: Player) -> bool:
	var query := PhysicsRayQueryParameters2D.create(global_position, target.global_position, Map.WALL_LAYER)
	return not get_world_2d().direct_space_state.intersect_ray(query).is_empty()


func _drink_potion() -> void:
	# При полном здоровье зелье не тратится.
	if potions_left <= 0 or health >= max_health:
		return
	potions_left -= 1
	_play_sound.rpc(Sounds.Id.POTION)
	health = minf(health + Build.CATALOG.potion.heal, max_health)


func _throw_smoke() -> void:
	if smoke_bombs_left <= 0:
		return
	smoke_bombs_left -= 1
	var throw: Vector2 = input_aim.limit_length(Build.CATALOG.smoke_bomb.throw_range)
	smoke_thrown.emit(position, position + throw)


# Доля урона, которую гасит броня: 0.39 для полного комплекта железа.
func _get_protection() -> float:
	var percent: float = 0.0
	for id in build.armor:
		if id != Build.NO_ARMOR:
			percent += Build.CATALOG.armor[id].protection
	return percent / 100.0


# Множитель скорости: 0.85 для полного комплекта железа.
func _get_speed_factor() -> float:
	var percent: float = 100.0
	for id in build.armor:
		if id != Build.NO_ARMOR:
			percent += Build.CATALOG.armor[id].speed_change
	var factor: float = percent / 100.0
	return factor * CARRY_SPEED_FACTOR if is_carrying else factor


# Восполняет все, что тратится за жизнь.
func _refill_items() -> void:
	var new_counts: PackedInt32Array = []
	for i in build.arrow_packs.size():
		new_counts.append(Build.CATALOG.arrows[i].pack_size * build.arrow_packs[i])
	arrow_counts = new_counts
	potions_left = build.potions
	smoke_bombs_left = build.smoke_bombs
	shield_durability = Build.CATALOG.shield.durability if build.has_shield else 0.0
	cooldowns.resize(weapons.size())
	cooldowns.fill(0.0)
	switch_left = 0.0


# Вызывается только на сервере.
func take_hit(hit: Hit) -> void:
	if is_dead:
		return
	if hit.attacker_team == team and not friendly_fire:
		return
	if is_blocking and _is_in_front(hit.direction):
		# Весь удар принимает щит, даже если этот удар его ломает.
		shield_durability = maxf(shield_durability - hit.damage * hit.shield_factor, 0.0)
		is_blocking = shield_durability > 0.0
		_play_sound.rpc(Sounds.Id.SHIELD)
		return

	if hit.arrow_id != Hit.NO_ARROW and Build.CATALOG.arrows[hit.arrow_id].effect_damage > 0.0:
		_start_effect(hit)
	_play_sound.rpc(Sounds.Id.HIT)
	_lose_health(hit.damage * (1.0 - _get_protection()), hit.attacker_id, hit.attacker_team)


func _is_in_front(direction: Vector2) -> bool:
	var half_angle: float = deg_to_rad(Build.CATALOG.shield.block_angle) / 2.0
	return absf(Vector2.from_angle(rotation).angle_to(direction)) <= half_angle


# Повторное попадание заменяет старую запись, то есть обновляет таймер.
func _start_effect(hit: Hit) -> void:
	effects[hit.arrow_id] = {
		"time_left": Build.CATALOG.arrows[hit.arrow_id].effect_duration,
		"attacker_id": hit.attacker_id,
		"attacker_team": hit.attacker_team,
	}
	effect_ids = PackedInt32Array(effects.keys())


func _update_effects(delta: float) -> void:
	for arrow_id: int in effects.keys():
		var arrow: ArrowData = Build.CATALOG.arrows[arrow_id]
		var effect: Dictionary = effects[arrow_id]
		var step: float = minf(delta, effect["time_left"])
		effect["time_left"] -= step
		if effect["time_left"] <= 0.0:
			effects.erase(arrow_id)
			effect_ids = PackedInt32Array(effects.keys())

		var damage: float = arrow.effect_damage / arrow.effect_duration * step
		if not arrow.effect_ignores_armor:
			damage *= 1.0 - _get_protection()
		_lose_health(damage, effect["attacker_id"], effect["attacker_team"])
		if is_dead:
			return


# Вызывается только на сервере, пока персонаж стоит в воде.
func extinguish() -> void:
	for arrow_id: int in effects.keys():
		if Build.CATALOG.arrows[arrow_id].is_extinguished_by_water:
			effects.erase(arrow_id)
			effect_ids = PackedInt32Array(effects.keys())


func _lose_health(amount: float, attacker_id: int, attacker_team: int) -> void:
	health -= amount
	if health < MIN_HEALTH:
		_die(attacker_id, attacker_team)


func _die(attacker_id: int, attacker_team: int) -> void:
	health = 0.0
	is_dead = true
	is_blocking = false
	is_carrying = false
	effects.clear()
	effect_ids = []
	deaths += 1
	respawn_left = RESPAWN_TIME
	# Сквозь убитого можно пройти, и удары по нему не попадают.
	collision_shape.set_deferred("disabled", true)
	_play_sound.rpc(Sounds.Id.DEATH)
	died.emit(self, attacker_id, attacker_team)


# Вызывается только на сервере.
func respawn(new_position: Vector2) -> void:
	is_dead = false
	health = max_health
	if next_build != null:
		equip(next_build)
		next_build = null
	else:
		_refill_items()
	position = new_position
	collision_shape.set_deferred("disabled", false)


# Сервер вызывает это во всех окнах, чтобы взмах увидели все.
@rpc("authority", "call_local", "reliable")
func _play_swing() -> void:
	swing_left = SWING_TIME


@rpc("authority", "call_local", "reliable")
func _play_sound(id: Sounds.Id) -> void:
	sounds.play(id, position)
