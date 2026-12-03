extends Control
signal saved
const QuizRulesData := preload("res://scripts/quiz/quiz_rules.gd")
@export var review_id := ""
@export var library_id := ""
@export var initial_visibility := "private"
@export var initial_leaderboard := true
@export var question_count := 0
var selected := "private"
func _ready() -> void:
	resized.connect(_apply_safe_area)
	_apply_safe_area.call_deferred()
	%Private.pressed.connect(select.bind("private"))
	%CodeOnly.pressed.connect(select.bind("code_only"))
	%Public.pressed.connect(select.bind("public"))
	%Cancel.pressed.connect(queue_free)
	%Apply.pressed.connect(apply)
	%Leaderboard.button_pressed = initial_leaderboard
	select(initial_visibility)
func select(value: String) -> void:
	selected = value if value in ["private","code_only","public"] else "private"
	%Private.set_pressed_no_signal(selected=="private")
	%CodeOnly.set_pressed_no_signal(selected=="code_only")
	%Public.set_pressed_no_signal(selected=="public")
	%Explanation.text = {"private":"Private: only you can play this version.","code_only":"Shared by code: anyone with the code can play it, but it is not listed publicly.","public":"Public: everyone using this sharing service can find and play it."}[selected]
	var too_short := question_count > 0 and question_count < QuizRulesData.MIN_QUESTIONS_FOR_GAME
	%Leaderboard.disabled = selected=="private" or too_short
	if too_short:
		%Limits.text = "Add at least %d questions to turn on a leaderboard." % QuizRulesData.MIN_QUESTIONS_FOR_GAME
	else:
		%Limits.text = "Public means everyone using this sharing service can find and play it. Existing results stay intact."
func apply() -> void:
	%Apply.disabled = true
	%Cancel.disabled = true
	var reply: Dictionary = await SharingService.api("/reviews/"+review_id+"/publish",HTTPClient.METHOD_POST,{"visibility":selected,"leaderboard_enabled":%Leaderboard.button_pressed})
	if not is_inside_tree(): return
	if reply.get("ok",false):
		var review: Dictionary = reply.get("review",{}) as Dictionary
		var code: String = str(review.get("code",""))
		var local_library_id := library_id
		if local_library_id.is_empty():
			local_library_id = SharingService.library_id_for_review(review_id)
		if not local_library_id.is_empty():
			SharingService.remember_publication(
				local_library_id,
				review_id,
				selected,
				bool(%Leaderboard.button_pressed) and selected != "private",
				int(review.get("review_version", 1)),
				str(review.get("code", "")))
		%Explanation.text = "Publication saved."
		if question_count > 0 and question_count < QuizRulesData.MIN_QUESTIONS_FOR_GAME:
			%Explanation.text += " Leaderboard is off until this quiz has at least %d questions." % QuizRulesData.MIN_QUESTIONS_FOR_GAME
		if selected != "private" and code != "":
			%Explanation.text += "\nJoin code: " + code
		%Apply.text = "Saved"
		%Apply.disabled = true
		%Cancel.text = "Close"
		%Cancel.disabled = false
		saved.emit()
	else:
		%Explanation.text = str(reply.get("error","Could not save visibility."))
		%Apply.disabled = false
		%Cancel.disabled = false

func _apply_safe_area() -> void:
	if OS.get_name()!="Android": return
	var safe := DisplayServer.get_display_safe_area()
	var dimensions := Vector2(DisplayServer.window_get_size())
	if not safe.has_area() or dimensions.x<=0 or dimensions.y<=0: return
	var ratio := size/dimensions
	var margin: MarginContainer = $Margin
	margin.offset_left = 40+maxf(0,safe.position.x)*ratio.x
	margin.offset_right = -40-maxf(0,dimensions.x-safe.end.x)*ratio.x
	margin.offset_top = 24+maxf(0,safe.position.y)*ratio.y
	margin.offset_bottom = -24-maxf(0,dimensions.y-safe.end.y)*ratio.y
