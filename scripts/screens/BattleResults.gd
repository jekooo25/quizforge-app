extends Control
## Scene-backed results view for one completed battle.

signal retry_missed
signal play_again
signal my_quizzes
signal return_to_menu
signal leaderboard

const MISSED_QUESTION_SCENE: PackedScene = preload("res://scenes/BattleMissedQuestion.tscn")
const QuizRules := preload("res://scripts/quiz/quiz_rules.gd")

@onready var title_label: Label = %ResultTitle
@onready var summary_label: Label = %ResultSummary
@onready var score_label: Label = %FinalScore
@onready var stars_label: Label = %StarsEarned
@onready var missed_list: VBoxContainer = %MissedList
@onready var perfect_run_label: Label = %PerfectRunLabel
@onready var retry_button: Button = %RetryButton
@onready var play_again_button: Button = %PlayAgainButton
@onready var my_quizzes_button: Button = %MyQuizzesButton
@onready var menu_button: Button = %MenuButton
@onready var leaderboard_button: Button = %LeaderboardButton
@onready var retry_score_button: Button = %RetryScoreButton
@onready var leaderboard_status: Label = %LeaderboardStatus

var _leaderboard_review_id := ""
var _result_data: Dictionary = {}
var _ranked_run := false
var _public_board_available := false
var _submission_failed := false
var _submitting := false


func _ready() -> void:
	retry_button.pressed.connect(func() -> void: retry_missed.emit())
	play_again_button.pressed.connect(func() -> void: play_again.emit())
	my_quizzes_button.pressed.connect(func() -> void: my_quizzes.emit())
	menu_button.pressed.connect(func() -> void: return_to_menu.emit())
	leaderboard_button.pressed.connect(_leaderboard_pressed)
	retry_score_button.pressed.connect(_retry_score_pressed)


func configure(result: Dictionary) -> void:
	_result_data = result.duplicate(true)
	var practice := bool(result.get("practice", false))
	_leaderboard_review_id = str(result.get("review_id", ""))
	_ranked_run = bool(result.get("ranked_run", false)) and not practice and not _leaderboard_review_id.is_empty()
	_public_board_available = not practice and str(result.get("visibility", "")) == "public" \
		and bool(result.get("leaderboard_enabled", false)) \
		and int(result.get("question_count", 0)) >= QuizRules.MIN_QUESTIONS_FOR_GAME
	_submission_failed = false
	_submitting = false
	leaderboard_button.visible = false
	retry_score_button.visible = false
	leaderboard_status.visible = false
	if _public_board_available:
		leaderboard_button.text = "View leaderboard"
		leaderboard_button.visible = true
		leaderboard_status.visible = true
		leaderboard_status.text = _unranked_reason(result)
	if _ranked_run:
		leaderboard_status.visible = true
		leaderboard_status.text = "Sending your score…"
		call_deferred("_submit_ranked_result")
	elif not _public_board_available:
		leaderboard_status.text = _unranked_reason(result)
		leaderboard_status.visible = not leaderboard_status.text.is_empty()
	var delivery := UITheme.sans("Shared quiz: results are saved for delivery. If offline, retry from Shared quizzes.",20,Color.WHITE)
	delivery.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	delivery.visible = bool(result.get("shared_quiz",false)) and not practice
	%LearningTip.get_parent().add_child(delivery)
	var won := bool(result.get("won", false))
	var correct := int(result.get("correct", 0))
	var answered := int(result.get("answered", 0))
	var unattempted := maxi(0, int(result.get("question_count", answered)) - answered)
	var incorrect := maxi(0, answered - correct)
	var accuracy := int(round(100.0 * float(correct) / float(maxi(answered, 1))))
	title_label.text = ("PRACTICE COMPLETE" if won else "KEEP PRACTICING") if practice else ("VICTORY!" if won else "DEFEAT")
	title_label.modulate = Color("7dda9f") if won else Color("e8695f")
	title_label.scale = Vector2(0.82, 0.82)
	title_label.pivot_offset = title_label.size * 0.5
	var title_tween := create_tween()
	title_tween.tween_property(title_label, "scale", Vector2.ONE, 0.26) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	summary_label.text = ("%d practised · %d recalled · %d to review · %d%% recall" if practice else "%d first attempts · %d correct · %d incorrect · %d%% accuracy") % [
		answered, correct, incorrect, accuracy]
	score_label.text = "Recalled %d of %d in practice" % [correct, answered] if practice else "Final score: %d  ·  Best combo: %d" % [int(result.get("score", 0)), int(result.get("best_streak", 0))]
	%RecallSummary.text = "Recall checks: %d/%d recalled · %d still to review" % [int(result.get("recall_correct", 0)), int(result.get("recall_attempted", 0)), result.get("missed", []).size()]
	%RecallSummary.visible = not practice and int(result.get("first_misses", 0)) > 0
	stars_label.text = "Practice keeps your battle score and Stars unchanged." if practice else "+%d Stars earned" % int(result.get("stars", 0))
	
	for child in missed_list.get_children():
		if child != perfect_run_label:
			child.queue_free()
	var missed: Array = result.get("missed", [])
	retry_button.disabled = missed.is_empty()
	perfect_run_label.visible = missed.is_empty()
	perfect_run_label.text = "All reviewed answers recalled! Try the full quiz later." if practice else ("Earlier mistakes recalled. Try again later to check retention." if int(result.get("first_misses", 0)) > 0 else "No missed answers in this encounter!")
	%LearningTip.text = ("You recalled these answers now. Revisit the full quiz later." if won else "Still unsure? Read the source, then practise the remaining questions.") if practice else "Read your missed answers below, then practise them without a timer or HP loss."
	if retry_button.disabled:
		play_again_button.grab_focus()
	else:
		retry_button.grab_focus()
	if not practice and unattempted > 0:
		if int(result.get("first_misses", 0)) == 0:
			perfect_run_label.text = "No mistakes among answered questions."
		%LearningTip.text += " %d questions were not reached; play the full quiz again to study them." % unattempted
	for i in missed.size():
		_add_missed_question(i, missed[i])


func _unranked_reason(result: Dictionary) -> String:
	var supplied := str(result.get("rank_reason", "")).strip_edges()
	if not supplied.is_empty():
		return supplied
	if bool(result.get("practice", false)) or str(result.get("timer_mode", "standard")) != "standard":
		return "Practice run: not ranked"
	if int(result.get("question_count", 0)) < QuizRules.MIN_QUESTIONS_FOR_GAME:
		return "This quiz needs at least %d questions for a leaderboard" % QuizRules.MIN_QUESTIONS_FOR_GAME
	if not bool(result.get("leaderboard_enabled", false)):
		return "Leaderboard is off"
	return "This run was not ranked."


func _leaderboard_pressed() -> void:
	leaderboard.emit()


func _retry_score_pressed() -> void:
	if _submission_failed:
		_submit_ranked_result()


func _submit_ranked_result() -> void:
	if _submitting or not _ranked_run:
		return
	_submitting = true
	leaderboard_status.visible = true
	leaderboard_status.text = "Sending your score…"
	var sent: Dictionary = await SharingService.send_pending()
	if not sent.get("ok", false):
		_submitting = false
		_submission_failed = true
		leaderboard_status.text = "Couldn't send your score. Retry."
		retry_score_button.visible = true
		return
	var board: Dictionary = await SharingService.api("/public/%s/leaderboard" % _leaderboard_review_id)
	_submitting = false
	if not board.get("ok", false):
		_submission_failed = true
		leaderboard_status.text = "Couldn't send your score. Retry."
		retry_score_button.visible = true
		return
	var rank := int(board.get("my_rank", 0))
	var player_count := int(board.get("player_count", 0))
	if rank > 0:
		leaderboard_status.text = "You're #%d of %d" % [rank, player_count]
	else:
		leaderboard_status.text = "Your score was sent."
	_submission_failed = false
	leaderboard_button.text = "View leaderboard"
	leaderboard_button.visible = true
	retry_score_button.visible = false


func _add_missed_question(index: int, question: Dictionary) -> void:
	var card := MISSED_QUESTION_SCENE.instantiate() as PanelContainer
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	missed_list.add_child(card)
	card.call("configure", index, question)
