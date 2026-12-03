class_name QuizCard
extends PanelContainer

signal play_requested(quiz_id: String)
signal action_requested(action_id: int, quiz_id: String, quiz_title: String)

@onready var quiz_title: Label = %QuizTitle
@onready var visibility_chip: Label = %VisibilityChip
@onready var source_chip: Label = %SourceChip
@onready var quiz_details: Label = %QuizDetails
@onready var quiz_score: Label = %QuizScore
@onready var play_button: Button = %PlayButton
@onready var menu_button: MenuButton = %MenuButton

var _quiz_id := ""
var _title := ""

func _ready() -> void:
	play_button.pressed.connect(func() -> void: play_requested.emit(_quiz_id))
	%OpenArea.pressed.connect(func() -> void: play_requested.emit(_quiz_id))
	var popup := menu_button.get_popup()
	popup.id_pressed.connect(_on_action_selected)
	_build_menu(false)

func _build_menu(has_leaderboard: bool) -> void:
	var popup := menu_button.get_popup()
	popup.clear()
	popup.add_item("▶  Play", 6)
	popup.add_item("↗  Share...", 5)
	popup.add_item("✎  Edit", 4)
	popup.add_item("✎  Rename", 0)
	popup.add_item("◉  Choose review mode", 3)
	if has_leaderboard:
		popup.add_item("▤  Check leaderboard", 7)
	popup.add_separator()
	popup.add_item("✕  Delete", 1)

func setup(quiz: Dictionary, detail_line: String, score_line: String) -> void:
	_quiz_id = str(quiz.get("id", ""))
	_title = str(quiz.get("title", "Untitled"))
	quiz_title.text = _title
	var publication: Dictionary = SharingService.publication_for(_quiz_id)
	var shared := QuizLibrary.is_shared(quiz)
	var joined: Dictionary = SharingService.state.joins.get(_quiz_id, {})
	var saved_origin := str(joined.get("origin", "shared"))
	var visibility := str(publication.get("visibility", quiz.get("visibility", "")))
	if visibility.is_empty() and shared:
		visibility = "code_only"
	if shared:
		# Saved copies use plain-language origin labels rather than exposing the
		# transport used to receive them.
		visibility_chip.text = "Public" if saved_origin == "public" else "Shared"
		source_chip.visible = false
	else:
		visibility_chip.text = "Public" if visibility == "public" else "Private"
		source_chip.visible = false
	quiz_details.text = detail_line
	quiz_score.text = score_line
	var review_id := str(publication.get("review_id", ""))
	if review_id.is_empty():
		review_id = str(SharingService.state.get("submissions", {}).get(_quiz_id, ""))
	if review_id.is_empty():
		review_id = str(SharingService.state.get("joins", {}).get(_quiz_id, {}).get("review_id", ""))
	var leaderboard_enabled := bool(publication.get("leaderboard_enabled", false))
	# Older code-shared saves predate publication metadata; retain their existing
	# leaderboard entry while new public cards require explicit enablement.
	if publication.is_empty() and shared:
		leaderboard_enabled = true
	_build_menu(not review_id.is_empty() and leaderboard_enabled and visibility in ["public", "code_only"])
	if QuizLibrary.is_shared(quiz):
		var popup := menu_button.get_popup()
		for id in [0, 2]:
			var index := popup.get_item_index(id)
			if index >= 0:
				popup.remove_item(index)

func _on_action_selected(action_id: int) -> void:
	if action_id == 6:
		play_requested.emit(_quiz_id)
		return
	action_requested.emit(action_id, _quiz_id, _title)
