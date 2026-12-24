extends CanvasLayer

@onready var players: Node2D = $"../Players"
@onready var lobby: Lobby = $"../Lobby"
@onready var battle: Battle = $"../Battle"
@onready var score_label: Label = $Panel/ScoreLabel


func _process(_delta: float) -> void:
	visible = Input.is_action_pressed("show_score") and battle.is_running
	if visible:
		score_label.text = _build_text()


func _build_text() -> String:
	var sorted_players: Array[Node] = players.get_children()
	sorted_players.sort_custom(_is_better)

	var lines: PackedStringArray = []
	if lobby.mode == MatchSettings.Mode.SOLO:
		for player: Player in sorted_players:
			lines.append(_get_player_line(player))
		return "\n".join(lines)

	for team in Lobby.TEAM_NAMES.size():
		lines.append("%s: %d" % [Lobby.TEAM_NAMES[team], battle.team_score[team]])
		for player: Player in sorted_players:
			if player.team == team:
				lines.append("    " + _get_player_line(player))
	return "\n".join(lines)


func _get_player_line(player: Player) -> String:
	var mark: String = " (вы)" if player.is_local else ""
	return "%s%s: убийств %d, смертей %d" % [player.player_name, mark, player.kills, player.deaths]


# Выше тот, у кого больше убийств, а при равенстве - меньше смертей.
func _is_better(a: Player, b: Player) -> bool:
	if a.kills != b.kills:
		return a.kills > b.kills
	return a.deaths < b.deaths
