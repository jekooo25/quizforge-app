extends Control
const Spells := preload("res://scripts/quiz/spell_questions.gd")

@export var imported_quiz: Dictionary = {}
@export var library_id := ""
@export var review_id := ""

var questions: Array = []
var current := 0
var correct := -1
var loading := true
var dirty := false
var saved_id := ""
var busy := false
var edit_generation := 0

@onready var choices: Array[LineEdit] = [%ChoiceA, %ChoiceB, %ChoiceC, %ChoiceD]
@onready var marks: Array[Button] = [%CorrectA, %CorrectB, %CorrectC, %CorrectD]
@onready var question_list: VBoxContainer = %QuestionList
@onready var editor_scroll: ScrollContainer = %Scroll
@onready var publish_button: Button = %Submit
@onready var validation_label: Label = %Validation
var default_variations: Dictionary = {}

func setup(payload: Dictionary) -> Control:
	imported_quiz = payload.duplicate(true)
	return self

func _ready() -> void:
	resized.connect(_apply_safe_area)
	_apply_safe_area.call_deferred()
	%Back.pressed.connect(request_back)
	%Save.pressed.connect(save_draft)
	publish_button.pressed.connect(_publish)
	%Add.pressed.connect(add_question)
	%Remove.pressed.connect(request_remove)
	%Discard.confirmed.connect(leave)
	%RemoveConfirm.confirmed.connect(remove_question)
	%ViewSource.pressed.connect(_toggle_source)
	for field in [%QuizTitle, %Question, %Explanation, %Quote]:
		field.text_changed.connect(mark_dirty)
		if field.has_signal("focus_entered"):
			field.focus_entered.connect(_keep_visible.bind(field))
	%Page.value_changed.connect(_page_changed)
	for field in choices:
		field.text_changed.connect(mark_dirty)
		field.focus_entered.connect(_keep_visible.bind(field))
	for i in marks.size():
		marks[i].pressed.connect(select_correct.bind(i))
	for field: Control in [%QuizTitle, %Question, %Explanation, %Quote]:
		default_variations[field] = field.theme_type_variation
	for field: Control in choices:
		default_variations[field] = field.theme_type_variation
	validation_label.text = ""
	%Status.text = "Saving creates a new draft. Your published version and results aren't changed."
	var quiz: Dictionary
	if review_id != "":
		busy = true
		var reply: Dictionary = await SharingService.api("/reviews")
		busy = false
		if not reply.get("ok", false):
			%Status.text = str(reply.get("error", "Could not load reviewer."))
			return
		for row: Dictionary in reply.reviews:
			if row.id == review_id:
				quiz = row
	else:
		quiz = imported_quiz if not imported_quiz.is_empty() else QuizLibrary.get_quiz(library_id)
	if quiz.is_empty():
		%Status.text = "Quiz could not be opened."
		return
	%QuizTitle.text = str(quiz.get("title", ""))
	questions = quiz.get("questions", []).duplicate(true)
	if questions.is_empty():
		%Status.text = "This quiz has no questions."
		return
	show_question()
	dirty = false
	loading = false

func mark_dirty(_value: Variant = null) -> void:
	if not loading:
		dirty = true
		edit_generation += 1
		%Saved.text = "Unsaved"
		_clear_inline_validation()
		_render_question_list()

func select_correct(index: int) -> void:
	correct = index
	for i in marks.size():
		marks[i].set_pressed_no_signal(i == index)
	mark_dirty()

func _page_changed(value: float) -> void:
	%SourceChip.text = "Source: page %d" % int(value)
	mark_dirty()

func pull() -> void:
	if questions.is_empty():
		return
	questions[current] = {
		"q": %Question.text.strip_edges(),
		"choices": choices.map(func(f: LineEdit) -> String: return f.text.strip_edges()),
		"correct": correct,
		"explanation": %Explanation.text.strip_edges(),
		"source_quote": %Quote.text.strip_edges(),
		"page": int(%Page.value),
	}

func show_question() -> void:
	loading = true
	var question: Dictionary = questions[current]
	%Question.text = str(question.get("q", ""))
	var bank: Array = question.get("choices", [])
	for i in 4:
		choices[i].text = str(bank[i]) if i < bank.size() else ""
	correct = int(question.get("correct", -1))
	for i in 4:
		marks[i].set_pressed_no_signal(i == correct)
	%Explanation.text = str(question.get("explanation", ""))
	%Quote.text = str(question.get("source_quote", ""))
	%Page.value = int(question.get("page", 0))
	%Counter.text = "Question %d of %d" % [current + 1, questions.size()]
	%SourceChip.text = "Source: page %d" % int(%Page.value)
	%Quote.visible = false
	_clear_inline_validation()
	_render_question_list()
	loading = false

func _render_question_list() -> void:
	if not is_instance_valid(question_list):
		return
	for child in question_list.get_children():
		child.queue_free()
	for i in questions.size():
		var chip := Button.new()
		chip.custom_minimum_size = Vector2(0, 58)
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chip.alignment = HORIZONTAL_ALIGNMENT_LEFT
		chip.theme_type_variation = &"MyQuizzesActiveTab" if i == current else &"MyQuizzesTab"
		chip.add_theme_font_size_override("font_size", 24)
		var problem := _question_has_problem(questions[i])
		chip.text = "%02d  %s" % [i + 1, "Needs attention" if problem else "Complete"]
		chip.tooltip_text = "This question needs attention." if problem else "This question is complete."
		chip.modulate = Color(1, 0.84, 0.84) if problem else Color.WHITE
		chip.pressed.connect(_select_question.bind(i))
		question_list.add_child(chip)

func _question_has_problem(question: Dictionary) -> bool:
	var q := str(question.get("q", "")).strip_edges()
	var bank: Array = question.get("choices", [])
	var seen: Dictionary = {}
	for value in bank:
		var text := str(value).strip_edges().to_lower()
		if text == "":
			return true
		seen[text] = true
	return q == "" or bank.size() != 4 or seen.size() != 4 or int(question.get("correct", -1)) < 0

func _select_question(index: int) -> void:
	if index == current:
		return
	pull()
	current = index
	show_question()

func add_question() -> void:
	if busy:
		return
	pull()
	questions.append({"q": "", "choices": ["", "", "", ""], "correct": -1})
	current = questions.size() - 1
	show_question()
	mark_dirty()

func request_remove() -> void:
	if busy:
		return
	if questions.size() <= 1:
		%Status.text = "Keep at least one question."
		return
	%RemoveConfirm.popup_centered()

func remove_question() -> void:
	if busy:
		return
	pull()
	questions.remove_at(current)
	current = mini(current, questions.size() - 1)
	show_question()
	mark_dirty()

func validate() -> Array[String]:
	pull()
	var issues: Array[String] = QuizData.validate(questions)
	if %QuizTitle.text.strip_edges() == "":
		issues.append("Enter a quiz title.")
	for i in questions.size():
		var question: Dictionary = questions[i]
		var bank: Array = question.get("choices", [])
		var seen: Dictionary = {}
		if str(question.get("q", "")).strip_edges() == "":
			issues.append("Question %d needs wording." % (i + 1))
		for value: Variant in bank:
			if str(value).strip_edges() == "":
				issues.append("Question %d has an empty answer." % (i + 1))
			seen[str(value).strip_edges().to_lower()] = true
		if seen.size() != 4:
			issues.append("Question %d needs four distinct answers." % (i + 1))
		if int(question.get("correct", -1)) < 0:
			issues.append("Question %d needs one correct answer." % (i + 1))
	_show_validation(issues)
	return issues

func _show_validation(issues: Array[String]) -> void:
	_clear_inline_validation()
	if issues.is_empty():
		%Status.text = "Saving creates a new draft. Your published version and results aren't changed."
		return
	%Status.text = issues[0]
	validation_label.text = " · ".join(issues.slice(0, mini(issues.size(), 2)))
	_set_invalid(%QuizTitle, %QuizTitle.text.strip_edges() == "")
	_set_invalid(%Question, %Question.text.strip_edges() == "")
	for i in choices.size():
		_set_invalid(choices[i], choices[i].text.strip_edges() == "")
	if correct < 0:
		validation_label.text += " · Select one correct answer."

func _set_invalid(control: Control, invalid: bool) -> void:
	if invalid:
		control.theme_type_variation = &"QuizEditorInvalidTextEdit" if control is TextEdit else &"QuizEditorInvalidLineEdit"
	else:
		control.theme_type_variation = default_variations.get(control, control.theme_type_variation)

func _clear_inline_validation() -> void:
	if not is_instance_valid(validation_label):
		return
	validation_label.text = ""
	for control: Control in [%QuizTitle, %Question, %Explanation, %Quote]:
		control.theme_type_variation = default_variations.get(control, control.theme_type_variation)
	for control: Control in choices:
		control.theme_type_variation = default_variations.get(control, control.theme_type_variation)

func save_draft() -> void:
	if busy:
		return
	var saved_generation := edit_generation
	var issues := validate()
	if not issues.is_empty():
		return
	busy = true
	%Save.disabled = true
	if review_id != "":
		var reply: Dictionary = await SharingService.api("/reviews/" + review_id + "/draft", HTTPClient.METHOD_POST, {"title": %QuizTitle.text.strip_edges(), "questions": SharingService.questions_payload(questions)})
		busy = false
		%Save.disabled = false
		if not reply.get("ok", false):
			%Status.text = str(reply.get("error", "Could not save."))
			return
		review_id = str(reply.review.id)
		%Status.text = "Saved a new private draft. Published versions and results are unchanged."
	else:
		var id := QuizLibrary.create_draft(%QuizTitle.text, questions, library_id)
		busy = false
		%Save.disabled = false
		if id == "":
			%Status.text = "Could not save draft. Try again."
			return
		library_id = id
		saved_id = id
		%Status.text = "Saved a new private draft. Published versions and results are unchanged."
	dirty = edit_generation != saved_generation
	%Saved.text = "Saved" if not dirty else "Unsaved"
	if dirty:
		%Status.text += " Unsaved edits remain."

func _publish() -> void:
	if busy:
		return
	if dirty:
		%Status.text = "Save this draft before publishing it."
		return
	if library_id.is_empty() and review_id.is_empty():
		%Status.text = "Save this quiz before publishing it."
		return
	busy = true
	publish_button.disabled = true
	var dialog: Control = preload("res://scenes/ShareQuizPreview.tscn").instantiate()
	dialog.library_id = library_id
	var quiz := QuizLibrary.get_quiz(library_id)
	dialog.quiz_title = str(quiz.get("title", %QuizTitle.text))
	dialog.return_scene = "res://scenes/my_quizzes.tscn"
	add_child(dialog)
	busy = false
	publish_button.disabled = false

func request_back() -> void:
	if busy:
		return
	if dirty:
		%Discard.popup_centered()
	else:
		leave()

func leave() -> void:
	Nav.call_deferred("show_screen", load("res://scenes/my_quizzes.tscn").instantiate())

func _toggle_source() -> void:
	%Quote.visible = not %Quote.visible
	%ViewSource.text = "Hide" if %Quote.visible else "View"

func _keep_visible(control: Control) -> void:
	editor_scroll.call_deferred("ensure_control_visible", control)

func _apply_safe_area() -> void:
	if OS.get_name() != "Android":
		return
	var safe := DisplayServer.get_display_safe_area()
	var dimensions := Vector2(DisplayServer.window_get_size())
	if not safe.has_area() or dimensions.x <= 0 or dimensions.y <= 0:
		return
	var ratio := size / dimensions
	var margin: MarginContainer = $Margin
	margin.offset_left = 24 + maxf(0, safe.position.x) * ratio.x
	margin.offset_right = -24 - maxf(0, dimensions.x - safe.end.x) * ratio.x
	margin.offset_top = 12 + maxf(0, safe.position.y) * ratio.y
	margin.offset_bottom = -12 - maxf(0, dimensions.y - safe.end.y) * ratio.y

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		request_back()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
		request_back()
