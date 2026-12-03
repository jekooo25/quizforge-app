extends Control
## Share controls for a saved quiz. Public publishing goes through the local
## sharing service so the quiz can appear in Explore and receive results.

@export var quiz_title := "Untitled quiz"
@export var return_scene := "res://scenes/my_quizzes.tscn"
@export var library_id := ""
const QuizRulesData := preload("res://scripts/quiz/quiz_rules.gd")

const SAMPLE_CODES := ["QF-7K3M", "QF-2P8R", "QF-9X4L"]
var _code_index := 0
var _is_public := false
var _leaderboard_enabled := false
var _publishing := false
var _updating_leaderboard := false
var _question_count := 0


func _ready() -> void:
	%QuizName.text = "Share \"%s\"" % quiz_title
	%Back.pressed.connect(_back)
	%Close.pressed.connect(_back)
	%GenerateCode.pressed.connect(_generate_code)
	%CopyCode.pressed.connect(_show_copy_hint.bind("Code ready to share."))
	%CopyLink.pressed.connect(_show_copy_hint.bind("Link ready to share."))
	%PublishPublicly.pressed.connect(_publish_publicly)
	%LeaderboardToggle.toggled.connect(_set_leaderboard)
	%CheckLeaderboard.pressed.connect(_check_leaderboard)
	var quiz := QuizLibrary.get_quiz(library_id)
	_question_count = int(quiz.get("questions", []).size())
	var publication: Dictionary = SharingService.publication_for(library_id)
	_is_public = str(publication.get("visibility", "")) == "public"
	_leaderboard_enabled = _is_public and _question_count >= QuizRulesData.MIN_QUESTIONS_FOR_GAME and bool(publication.get("leaderboard_enabled", true))
	_update_public_state()
	_update_share_values()


func _update_share_values() -> void:
	var publication: Dictionary = SharingService.publication_for(library_id)
	var saved_code := str(publication.get("code", "")).strip_edges()
	var code: String = saved_code if _is_public and not saved_code.is_empty() else str(SAMPLE_CODES[_code_index])
	%CodeValue.text = code
	%LinkValue.text = "quizforge.app/join/" + code


func _generate_code() -> void:
	if _is_public:
		%Status.text = "Public sharing uses the server's active code."
		return
	_code_index = (_code_index + 1) % SAMPLE_CODES.size()
	_update_share_values()
	%Status.text = "New sample code generated for the preview."


func _show_copy_hint(message: String) -> void:
	%Status.text = message


func _publish_publicly() -> void:
	if _publishing or _is_public:
		return
	if library_id.is_empty():
		%Status.text = "Save this quiz before publishing it publicly."
		return
	_publishing = true
	%PublishPublicly.disabled = true
	%Status.text = "Publishing…"
	if SharingService.LOCAL_PUBLISHING:
		var local_reply: Dictionary = SharingService.publish_local(library_id, true)
		if local_reply.get("ok", false):
			_apply_local_publication(local_reply)
		else:
			_finish_publish_error(str(local_reply.get("error", "Could not publish this quiz locally.")))
		return
	# Always refresh the submission for the current logged-in owner. A saved
	# submission ID can belong to an earlier demo account, so trusting it would
	# make the server correctly reject the current owner.
	var submitted: Dictionary = await SharingService.submit_quiz(library_id)
	if not submitted.get("ok", false):
		_finish_publish_error(str(submitted.get("error", "Could not save this quiz for publishing.")))
		return
	var review_id := ""
	var submitted_review: Variant = submitted.get("review", {})
	if submitted_review is Dictionary:
		review_id = str(submitted_review.get("id", ""))
	if review_id.is_empty():
		review_id = _review_id()
	if review_id.is_empty():
		_finish_publish_error("The sharing service did not return a saved version.")
		return
	var reply: Dictionary = await SharingService.api("/reviews/%s/publish" % review_id, HTTPClient.METHOD_POST, {
		"visibility": "public",
		# Public quizzes start leaderboard-enabled so players who finish a
		# battle are included immediately. The owner can turn it off below.
		"leaderboard_enabled": true,
	})
	if not reply.get("ok", false):
		_finish_publish_error(str(reply.get("error", "Could not publish this quiz.")))
		return
	var review: Variant = reply.get("review", {})
	var review_version := 1
	if review is Dictionary:
		review_version = int(review.get("review_version", 1))
		_leaderboard_enabled = bool(review.get("leaderboard_enabled", false))
	SharingService.remember_publication(library_id, review_id, "public", _leaderboard_enabled, review_version, str(review.get("code", "")))
	_is_public = true
	_publishing = false
	_update_public_state()
	%Status.text = "Published publicly. Search for this title in Explore."


func _apply_local_publication(reply: Dictionary) -> void:
	var review: Dictionary = reply.get("review", {}) as Dictionary
	_is_public = true
	_leaderboard_enabled = bool(review.get("leaderboard_enabled", true))
	_publishing = false
	_update_public_state()
	_update_share_values()
	%Status.text = "Published locally for this demo. Search for this title in Explore."


func _finish_publish_error(message: String) -> void:
	_publishing = false
	_update_public_state()
	%Status.text = message


func _on_real_publication_saved() -> void:
	var publication: Dictionary = SharingService.publication_for(library_id)
	_is_public = str(publication.get("visibility", "")) == "public"
	_leaderboard_enabled = bool(publication.get("leaderboard_enabled", false))
	_update_public_state()
	_update_share_values()
	%Status.text = "Publication saved. The quiz is now Public."


func _set_leaderboard(enabled: bool) -> void:
	if _question_count > 0 and _question_count < QuizRulesData.MIN_QUESTIONS_FOR_GAME:
		_leaderboard_enabled = false
		_update_public_state()
		%Status.text = "Add at least %d questions to turn on a leaderboard." % QuizRulesData.MIN_QUESTIONS_FOR_GAME
		return
	if not _is_public:
		_leaderboard_enabled = false
		_update_public_state()
		return
	if _updating_leaderboard:
		return
	var review_id := _review_id()
	var local_publication: Dictionary = SharingService.publication_for(library_id)
	if bool(local_publication.get("local", false)):
		_leaderboard_enabled = enabled
		SharingService.update_local_publication(library_id, enabled)
		_update_public_state()
		%Status.text = "Leaderboard enabled for this public quiz." if enabled else "Leaderboard turned off for this quiz."
		return
	if review_id.is_empty():
		_leaderboard_enabled = enabled
		_update_public_state()
		%Status.text = "Leaderboard preview changed. Publish the saved version to apply it."
		return
	_updating_leaderboard = true
	%LeaderboardToggle.disabled = true
	var reply: Dictionary = await SharingService.api("/reviews/%s/publish" % review_id, HTTPClient.METHOD_POST, {
		"visibility": "public",
		"leaderboard_enabled": enabled,
	})
	_updating_leaderboard = false
	if not reply.get("ok", false):
		_leaderboard_enabled = not enabled
		_update_public_state()
		%Status.text = str(reply.get("error", "Could not update the leaderboard setting."))
		return
	_leaderboard_enabled = enabled
	var review: Variant = reply.get("review", {})
	var review_version := 1
	if review is Dictionary:
		_leaderboard_enabled = bool(review.get("leaderboard_enabled", enabled))
		review_version = int(review.get("review_version", 1))
	SharingService.remember_publication(library_id, review_id, "public", _leaderboard_enabled, review_version, str(review.get("code", "")))
	_update_public_state()
	%Status.text = "Leaderboard enabled for this public quiz." if _leaderboard_enabled else "Leaderboard turned off for this quiz."


func _update_public_state() -> void:
	var too_short := _question_count > 0 and _question_count < QuizRulesData.MIN_QUESTIONS_FOR_GAME
	%VisibilityChip.text = "Public" if _is_public else "Private"
	%PublishPublicly.text = "Published publicly" if _is_public else "Publish publicly"
	%PublishPublicly.disabled = _is_public
	%LeaderboardToggle.disabled = not _is_public or too_short
	%LeaderboardToggle.set_pressed_no_signal(_leaderboard_enabled)
	%LeaderboardToggle.text = "Leaderboard: on" if _leaderboard_enabled else "Leaderboard: off"
	%PublicHint.text = "Add at least %d questions to turn on a leaderboard." % QuizRulesData.MIN_QUESTIONS_FOR_GAME if too_short else "Public quizzes appear in Explore so everyone can find and play them."
	%CheckLeaderboard.visible = _is_public and _leaderboard_enabled


func _check_leaderboard() -> void:
	var review_id := _review_id()
	if review_id.is_empty():
		%Status.text = "Publish this quiz before opening its leaderboard."
		return
	var board: Control = load("res://scenes/PublicLeaderboard.tscn").instantiate()
	board.review_id = review_id
	board.return_scene = "res://scenes/my_quizzes.tscn"
	Nav.show_screen(board)


func _review_id() -> String:
	var publication: Dictionary = SharingService.publication_for(library_id)
	var review_id := str(publication.get("review_id", ""))
	if review_id.is_empty():
		var submissions: Variant = SharingService.state.get("submissions", {})
		if submissions is Dictionary:
			review_id = str(submissions.get(library_id, ""))
	return review_id


func _back() -> void:
	Nav.call_deferred("show_screen", load(return_scene).instantiate())


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
		_back()
