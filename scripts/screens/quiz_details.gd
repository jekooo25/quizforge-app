extends "res://scripts/screens/review_mode_select.gd"
var selected_mode := ""


func _ready() -> void:
	super._ready()
	%Start.pressed.connect(start_selected)
	%AddQuestions.pressed.connect(_open_editor)
	var quiz:=QuizLibrary.get_quiz(library_id)
	if quiz.is_empty():
		%VisibilityChip.visible = false
		%QuestionGate.visible = false
		%AddQuestions.visible = false
		%Status.visible = true
		%Status.text = "This quiz is unavailable. Go back and choose another."
		%Start.disabled = true
		return
	var questions: Array = quiz.get("questions", [])
	var joined: Dictionary = SharingService.state.joins.get(library_id, {})
	var publication: Dictionary = SharingService.publication_for(library_id)
	var visibility := str(joined.get("visibility", publication.get("visibility", "private")))
	if visibility.is_empty():
		visibility = "private"
	var author := str(joined.get("author", quiz.get("author", Nav.user.get("username", "Player"))))
	if author.is_empty():
		author = "Player"
	%VisibilityChip.text = visibility.replace("code_only", "Code").capitalize()
	%VisibilityChip.visible = true
	%Meta.text = "%d questions · by %s" % [questions.size(), author]
	if joined.has("review_version"):
		%Meta.text += " · v%d" % int(joined.review_version)
	%Progress.text = QuizLibrary.last_score_text(quiz)
	%Status.visible = true
	%Status.text = "Choose a mode to begin."
	var needs_more := maxi(0, QuizRules.MIN_QUESTIONS_FOR_GAME - questions.size())
	var under_minimum := needs_more > 0
	%QuestionGate.visible = under_minimum
	%QuestionGate.text = "Needs %d more question%s" % [needs_more, "" if needs_more == 1 else "s"]
	%AddQuestions.visible = under_minimum
	%BattleReason.text = "Add questions before starting a battle." if under_minimum else ("Answer multiple-choice questions in a creature battle." if not %BattleButton.disabled else "Some questions are incomplete. Open the editor to fix them.")
	%SpellReason.text = "Complete sentences using a word bank." if spell_count > 0 else "Needs more content. Add source-supported sentences in the editor."
	%SpellCount.text = "%d source-supported sentence%s" % [spell_count, "" if spell_count == 1 else "s"] if spell_count > 0 else "Needs more content"
	%SpellCard.visible = spell_count > 0
	%BattleButton.disabled = %BattleButton.disabled or under_minimum
	%Start.disabled = under_minimum or (%BattleButton.disabled and %SpellButton.disabled)
	%BackButton.text = "Shared quizzes" if QuizLibrary.is_shared({"id": library_id, "source": quiz.get("source", "")}) else "My quizzes"
	if not %BattleButton.disabled:
		select_mode("battle")
	elif not %SpellButton.disabled:
		select_mode("word_bank")
	else:
		%Start.disabled = true


func _open_editor() -> void:
	var editor := load("res://scenes/QuizEditor.tscn").instantiate() as Control
	editor.library_id = library_id
	Nav.show_screen(editor)
func open_battle() -> void:
	select_mode("battle")
func open_spell() -> void:
	select_mode("word_bank")
func select_mode(mode: String) -> void:
	if mode == "battle" and %BattleButton.disabled:
		return
	if mode == "word_bank" and %SpellButton.disabled:
		return
	selected_mode = mode
	%BattleButton.theme_type_variation = &"QuizModeCardButtonSelected" if mode == "battle" else &"QuizModeCardButton"
	%SpellButton.theme_type_variation = &"QuizModeCardButtonSelected" if mode == "word_bank" else &"QuizModeCardButton"
	%BattleButton.set_pressed_no_signal(mode == "battle")
	%SpellButton.set_pressed_no_signal(mode == "word_bank")
	%Start.text = "Start battle" if mode == "battle" else "Start word bank"
	%Start.disabled = false
func start_selected() -> void:
	if %Start.disabled:return
	if selected_mode=="battle":super.open_battle()
	elif selected_mode=="word_bank":super.open_spell()
