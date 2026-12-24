extends CanvasLayer

const GAP: String = "     "

@onready var players: Node2D = $"../Players"
@onready var crown: Crown = $"../Crown"
@onready var lobby: Lobby = $"../Lobby"
@onready var battle: Battle = $"../Battle"
@onready var items_label: Label = $ItemsLabel
@onready var match_label: Label = $MatchLabel


func _process(_delta: float) -> void:
	visible = battle.is_running
	if not visible:
		return
	# Свой персонаж назван номером этого окна в сети.
	var player: Player = players.get_node_or_null(str(multiplayer.get_unique_id()))
	items_label.text = ""
	if player != null:
		items_label.text = _get_supplies_text(player) + "\n" + _get_keys_text(player)
	match_label.text = "%s     %d:%02d" % [_get_score_text(player), floori(battle.seconds_left / 60.0), battle.seconds_left % 60]
	if lobby.mode == MatchSettings.Mode.CROWN:
		match_label.text += "\n" + _get_crown_text()


func _get_score_text(player: Player) -> String:
	if lobby.mode == MatchSettings.Mode.SOLO:
		return "Ваши убийства: %d" % (player.kills if player != null else 0)
	return "Синие %d : %d Красные" % [battle.team_score[Lobby.BLUE], battle.team_score[Lobby.RED]]


func _get_crown_text() -> String:
	var carrier: Player = crown.get_carrier()
	if carrier == null:
		return "Корона свободна"
	return "Корону несет %s (%s)" % [carrier.player_name, Lobby.TEAM_NAMES[carrier.team].to_lower()]


# Верхняя строка: стрелы и щит. Выбранные стрелы в квадратных скобках.
func _get_supplies_text(player: Player) -> String:
	var parts: PackedStringArray = []
	for i in player.arrow_counts.size():
		if player.arrow_counts[i] > 0:
			var text: String = "%s: %d" % [Build.CATALOG.arrows[i].display_name, player.arrow_counts[i]]
			parts.append("[%s]" % text if i == player.input_arrow else text)
	if player.shield_durability > 0.0:
		parts.append("%s: %d" % [Build.CATALOG.shield.display_name, ceili(player.shield_durability)])
	return GAP.join(parts)


# Нижняя строка: предметы на клавишах. Оружие в руках в квадратных скобках.
func _get_keys_text(player: Player) -> String:
	var parts: PackedStringArray = []
	for i in player.weapons.size():
		var text: String = "%d %s" % [i + 1, player.weapons[i].display_name]
		parts.append("[%s]" % text if i == player.weapon_index else text)
	if player.potions_left > 0:
		parts.append("%d %s: %d" % [player.get_potion_key(), Build.CATALOG.potion.display_name, player.potions_left])
	if player.smoke_bombs_left > 0:
		parts.append("%d %s: %d" % [player.get_smoke_key(), Build.CATALOG.smoke_bomb.display_name, player.smoke_bombs_left])
	return GAP.join(parts)
