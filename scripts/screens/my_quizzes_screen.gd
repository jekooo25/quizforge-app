extends Control
## Quiz library behavior for scenes/my_quizzes.tscn.

const QUIZ_CARD_SCENE: PackedScene = preload("res://scenes/quiz_card.tscn")

@onready var search_box: LineEdit = %SearchBox
@onready var sort_option: OptionButton = %SortOption
@onready var quiz_list: VBoxContainer = %QuizList
@onready var quiz_scroll: ScrollContainer = %QuizScroll
@onready var empty_state_box: VBoxContainer = %EmptyStateBox
@onready var empty_state: Label = %EmptyState
@onready var upload_reviewer_button: Button = %UploadReviewerButton
@onready var main_menu_button: Button = %MainMenuButton
@onready var my_quizzes_pane: VBoxContainer = %MyQuizzesPane
@onready var browse_shared_pane: VBoxContainer = %BrowseSharedPane
@onready var progress_pane: VBoxContainer = %ProgressPane
@onready var filter_row: HBoxContainer = %FilterRow
@onready var my_quizzes_tab: Button = %MyQuizzesTab
@onready var browse_shared_tab: Button = %BrowseSharedTab
@onready var progress_tab: Button = %ProgressTab
@onready var enter_code_button: Button = %EnterCodeButton
@onready var empty_enter_code_button: Button = %EmptyEnterCodeButton
@onready var empty_explore_button: Button = %EmptyExploreButton
@onready var offline_notice: Label = %OfflineNotice
@onready var code_dialog: PanelContainer = %CodeDialog
@onready var code_field: LineEdit = %CodeField
@onready var code_status: Label = %CodeStatus
@onready var code_cancel_button: Button = %CodeCancelButton
@onready var code_join_button: Button = %CodeJoinButton
@onready var rename_dialog: AcceptDialog = %RenameDialog
@onready var rename_title: LineEdit = %RenameTitle
@onready var delete_dialog: ConfirmationDialog = %DeleteDialog

var all_quizzes: Array = []
@export var initial_tab := "quizzes"
var busy := false
var _tab := "quizzes"
## Shared/public networking is retained for development, but it is not part of
## the offline presentation path. Launch with --show-wip to expose it.
var _show_wip := false
var _pending_rename_id := ""
var _pending_delete_id := ""


func _ready() -> void:
	_show_wip = OS.get_cmdline_user_args().has("--show-wip")
	# Explore is now a real route into the existing public-quiz browser.
	progress_tab.visible = true
	# The UI-only library layout provides the Explore tab; keep the empty-state
	# action row limited to its Upload reviewer and Enter a Code actions.
	empty_explore_button.visible = false
	sort_option.add_item("Recent")
	sort_option.add_item("A–Z")
	search_box.text_changed.connect(_on_filter_changed)
	sort_option.item_selected.connect(_on_filter_changed)
	main_menu_button.pressed.connect(_on_main_menu_pressed)
	upload_reviewer_button.pressed.connect(_on_upload_reviewer_pressed)
	my_quizzes_tab.pressed.connect(show_tab.bind("quizzes"))
	browse_shared_tab.pressed.connect(show_tab.bind("saved"))
	progress_tab.pressed.connect(_open_explore)
	enter_code_button.pressed.connect(_open_code_dialog)
	empty_enter_code_button.pressed.connect(_open_code_dialog)
	empty_explore_button.pressed.connect(_open_explore)
	code_cancel_button.pressed.connect(_close_code_dialog)
	code_join_button.pressed.connect(_join_from_dialog)
	rename_dialog.confirmed.connect(_on_rename_confirmed)
	delete_dialog.confirmed.connect(_on_delete_confirmed)
	_tab = "saved" if initial_tab == "browse" else initial_tab
	_refresh_list()
	show_tab(_tab)


func show_tab(tab_name: String) -> void:
	if tab_name == "browse":
		tab_name = "saved"
	if tab_name == "explore":
		_open_explore()
		return
	if tab_name not in ["quizzes", "saved", "explore", "progress"]:
		return
	_tab = tab_name
	my_quizzes_pane.visible = _tab in ["quizzes", "saved"]
	%SharedJoin.visible = false
	browse_shared_pane.visible = _tab == "explore"
	progress_pane.visible = _tab == "progress"
	filter_row.visible = false
	_set_tab_style(my_quizzes_tab, _tab == "quizzes")
	_set_tab_style(browse_shared_tab, _tab == "saved")
	_set_tab_style(progress_tab, false)
	_on_filter_changed()
	if _tab == "progress":
		_render_progress()

func _render_progress() -> void:
	for child: Node in progress_pane.get_children():
		if child.name != "ProgressState":
			progress_pane.remove_child(child)
			child.queue_free()
	var quizzes: Array = QuizLibrary.all()
	if quizzes.is_empty():
		%ProgressState.text = "Play a quiz to start tracking your progress."
		return
	%ProgressState.text = "Progress by quiz"
	for quiz_value: Variant in quizzes:
		var quiz: Dictionary = quiz_value as Dictionary
		var card: PanelContainer = PanelContainer.new()
		card.custom_minimum_size = Vector2(0, 76)
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		card.add_child(row)
		var title: Label = Label.new()
		title.text = str(quiz.get("title", "Untitled quiz"))
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		title.add_theme_font_size_override("font_size", 20)
		row.add_child(title)
		var attempts: int = int(quiz.get("play_count", 0))
		var score: String = QuizLibrary.last_score_text(quiz)
		var result: String = ""
		if attempts > 0:
			result = "%d attempt%s · %s · %s" % [attempts, "" if attempts == 1 else "s", score, "Victory" if bool(quiz.get("won", false)) else "Keep practising"]
		else:
			result = "Not started"
		var detail: Label = Label.new()
		detail.text = result
		detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		detail.add_theme_font_size_override("font_size", 18)
		row.add_child(detail)
		progress_pane.add_child(card)


func _set_tab_style(button: Button, active: bool, is_soon := false) -> void:
	if active:
		button.theme_type_variation = &"MyQuizzesActiveTab"
	elif is_soon:
		button.theme_type_variation = &"MyQuizzesSoonTab"
	else:
		button.theme_type_variation = &"MyQuizzesTab"


func _refresh_list() -> void:
	all_quizzes = QuizLibrary.all()
	_on_filter_changed()


func _on_filter_changed(_dummy = null) -> void:
	for child in quiz_list.get_children():
		quiz_list.remove_child(child)
		child.queue_free()

	var search_text := search_box.text.to_lower()
	var filtered: Array = []
	var shelf_count := 0
	for quiz in all_quizzes:
		var is_saved := QuizLibrary.is_shared(quiz)
		if (_tab == "saved") != is_saved:
			continue
		shelf_count += 1
		if search_text == "" or str(quiz.get("title", "")).to_lower().contains(search_text):
			filtered.append(quiz)

	if sort_option.selected == 1:
		filtered.sort_custom(func(a, b) -> bool:
			return str(a.get("title", "")).to_lower() < str(b.get("title", "")).to_lower())

	filter_row.visible = shelf_count > 0
	var has_no_results := filtered.is_empty()
	empty_state_box.visible = has_no_results
	quiz_scroll.visible = not has_no_results
	upload_reviewer_button.visible = shelf_count == 0 and _tab == "quizzes"
	if has_no_results:
		if shelf_count == 0:
			empty_state.text = "No quizzes yet. Create one or enter a share code to get started." if _tab == "quizzes" else "No saved quizzes yet. Enter a code or explore public quizzes."
		else:
			empty_state.text = "No quizzes match your search."
		return

	for quiz in filtered:
		_add_quiz_card(quiz)


func _add_quiz_card(quiz: Dictionary) -> void:
	var card: QuizCard = QUIZ_CARD_SCENE.instantiate() as QuizCard
	quiz_list.add_child(card)
	var score := _format_score_line(quiz)
	card.setup(quiz, _format_detail_line(quiz), score)
	card.play_requested.connect(_on_play_requested)
	card.action_requested.connect(_on_menu_pressed)


func _format_detail_line(quiz: Dictionary) -> String:
	var detail: String="%d questions" % int(quiz.get("count",0))
	var joined: Dictionary=SharingService.state.joins.get(str(quiz.id),{})
	if _tab == "saved":
		if str(joined.get("origin", "shared")) == "public":
			detail = "Public marketplace · %d questions" % int(quiz.get("count", 0))
		else:
			var author := str(joined.get("author", "another player"))
			detail = "Shared by %s · %d questions" % [author, int(quiz.get("count", 0))]
	elif joined.get("author","")!="":
		detail+=" · "+str(joined.author)
	if joined.has("review_version"):detail+=" · v%d" % int(joined.review_version)
	return detail


func _format_score_line(quiz: Dictionary) -> String:
	return QuizLibrary.last_score_text(quiz)


func _on_play_requested(quiz_id: String) -> void:
	var picker: Control = load("res://scenes/QuizDetails.tscn").instantiate()
	picker.library_id = quiz_id
	Nav.show_screen(picker)


func _on_menu_pressed(action_id: int, quiz_id: String, current_title: String) -> void:
	if action_id == 5:
		var share: Control = load("res://scenes/ShareQuizPreview.tscn").instantiate()
		share.quiz_title = current_title
		share.library_id = quiz_id
		share.return_scene = "res://scenes/my_quizzes.tscn"
		Nav.show_screen(share)
		return
	if action_id == 7:
		var publication: Dictionary = SharingService.publication_for(quiz_id)
		var review_id := str(publication.get("review_id", ""))
		if review_id.is_empty():
			review_id = str(SharingService.state.get("submissions", {}).get(quiz_id, ""))
		if review_id.is_empty():
			review_id = str(SharingService.state.get("joins", {}).get(quiz_id, {}).get("review_id", ""))
		var board: Control = load("res://scenes/PublicLeaderboard.tscn").instantiate()
		board.review_id = review_id
		board.return_scene = "res://scenes/my_quizzes.tscn"
		Nav.show_screen(board)
		return
	if action_id == 4:
		var editor: Control = load("res://scenes/QuizEditor.tscn").instantiate()
		editor.library_id = quiz_id
		Nav.show_screen(editor)
		return
	if action_id == 3:
		var picker: Control=load("res://scenes/ReviewModeSelect.tscn").instantiate()
		picker.library_id=quiz_id
		Nav.show_screen(picker)
		return
	if action_id == 0:
		_pending_rename_id = quiz_id
		rename_title.text = current_title
		rename_dialog.popup_centered()
	elif action_id == 1:
		_pending_delete_id = quiz_id
		delete_dialog.dialog_text = "Delete this quiz?"
		delete_dialog.popup_centered()


func _on_rename_confirmed() -> void:
	var new_title := rename_title.text.strip_edges()
	if new_title != "":
		QuizLibrary.rename(_pending_rename_id, new_title)
		_refresh_list()


func _on_delete_confirmed() -> void:
	QuizLibrary.remove(_pending_delete_id)
	_refresh_list()


func _on_upload_reviewer_pressed() -> void:
	Nav.show_screen(load("res://scenes/UploadReviewer.tscn").instantiate())


func _on_main_menu_pressed() -> void:
	Nav.show_screen(load("res://scenes/HomeScreen.tscn").instantiate())


func _open_explore() -> void:
	Nav.show_screen(load("res://scenes/PublicQuizzes.tscn").instantiate())


func _open_code_dialog() -> void:
	code_dialog.visible = true
	code_status.visible = false
	code_status.text = ""
	code_field.clear()
	code_field.grab_focus()


func _close_code_dialog() -> void:
	code_dialog.visible = false


func _join_from_dialog() -> void:
	if busy:
		return
	var code := code_field.text.strip_edges().to_upper()
	if code.is_empty():
		code_status.text = "Enter the code first."
		code_status.visible = true
		return
	busy = true
	code_join_button.disabled = true
	code_status.text = "Joining..."
	code_status.visible = true
	var reply: Dictionary = await SharingService.join_quiz(code)
	busy = false
	code_join_button.disabled = false
	if not is_inside_tree():
		return
	if not reply.get("ok", false):
		code_status.text = "We couldn't join with that code. Check it and try again."
		offline_notice.visible = true
		return
	code_status.text = "Added to Saved. You can play it offline."
	code_field.clear()
	_refresh_list()
	show_tab("saved")


func join_shared() -> void:
	if busy:return
	busy=true
	var controls: Control=%SharedJoin
	controls.get_node("%Join").disabled=true
	controls.get_node("%Status").visible=true
	controls.get_node("%Status").text="Joining..."
	var reply: Dictionary=await SharingService.join_quiz(controls.get_node("%Code").text.strip_edges().to_upper())
	busy=false
	if not is_inside_tree():return
	controls.get_node("%Join").disabled=false
	if not reply.get("ok",false):
		controls.get_node("%Status").text=str(reply.get("error","Could not join."))
		return
	controls.get_node("%Code").clear()
	search_box.clear()
	_refresh_list()
	controls.get_node("%Entry").visible=false
	controls.get_node("%ToggleCode").set_pressed_no_signal(false)
	controls.get_node("%Status").text="Added to Shared Quizzes. Open the quiz below to start."
func send_results() -> void:
	if busy:return
	busy=true
	var reply: Dictionary=await SharingService.send_pending()
	busy=false
	if is_inside_tree():
		%SharedJoin.get_node("%Send").visible=not SharingService.state.outbox.is_empty()
		%SharedJoin.get_node("%Status").visible=true
		%SharedJoin.get_node("%Status").text="All saved results sent." if reply.get("ok",false) else str(reply.get("error","Results remain saved."))

func toggle_code(show_entry: bool) -> void:
	%SharedJoin.get_node("%Entry").visible=show_entry
	if show_entry:%SharedJoin.get_node("%Code").grab_focus()
