extends PanelContainer
func configure(row: Dictionary) -> void:
	var rank := int(row.get("rank", 0))
	%Rank.text = "★" if rank == 1 else str(rank)
	%Nickname.text = str(row.get("username", row.get("nickname", "Player")))
	%Accuracy.text = "%d/%d" % [int(row.get("correct", 0)), int(row.get("answered", 0))]
	if rank == 1:
		%Rank.add_theme_color_override("font_color", Color(1.0, 0.67, 0.08, 1.0))
