extends Control
const Card := preload("res://scenes/PublicQuizCard.tscn")
@export var return_scene := "res://scenes/SharedQuizzes.tscn"
var busy := false
var selected_category := ""
var search_text := ""
@onready var profile_button: Button = get_node_or_null("TopBar/Profile") as Button
@onready var settings_button: Button = get_node_or_null("TopBar/Settings") as Button
func _ready() -> void:
	resized.connect(_apply_safe_area)
	_apply_safe_area.call_deferred()
	if profile_button != null:
		profile_button.pressed.connect(_show_profile_hint)
	if settings_button != null:
		settings_button.pressed.connect(_open_settings)
	_configure_home_actions()
	%Nickname.text = str(Nav.user.get("leaderboard_nickname",""))
	%Nickname.text_changed.connect(func(value: String) -> void: Nav.user["leaderboard_nickname"] = value)
	%SearchBox.text_changed.connect(func(value: String) -> void:
		search_text = value.strip_edges().to_lower()
		refresh())
	%Back.pressed.connect(back)
	%Refresh.pressed.connect(refresh)
	for category in ["English", "Science", "Math"]:
		%CategoryGrid.get_node(category).pressed.connect(_select_category.bind(category))
	refresh()
func refresh() -> void:
	if busy: return
	busy = true
	%Refresh.disabled = true
	%Status.text = "Loading public quizzes..."
	var reply: Dictionary = await SharingService.api("/public")
	busy = false
	if not is_inside_tree(): return
	%Refresh.disabled = false
	for child in %Items.get_children():
		%Items.remove_child(child)
		child.queue_free()
	var quizzes: Array = []
	if reply.get("ok", false):
		quizzes.assign(reply.get("quizzes", []))
	for local_quiz: Dictionary in SharingService.local_public_quizzes():
		var duplicate := false
		for existing: Dictionary in quizzes:
			if str(existing.get("id", "")) == str(local_quiz.get("id", "")) or str(existing.get("review_id", "")) == str(local_quiz.get("review_id", "")):
				duplicate = true
				break
		if not duplicate:
			quizzes.append(local_quiz)
	if quizzes.is_empty():
		# Keep connection details out of the player-facing marketplace copy.
		%Status.text = "No public quizzes yet. Publish one locally to see it here."
		return
	if search_text != "":
		quizzes = quizzes.filter(func(q):
			return search_text in (str(q.get("title", "")) + " " + str(q.get("category", ""))).to_lower())
	if selected_category != "":
		quizzes = quizzes.filter(func(q):
			var text := (str(q.get("title", "")) + " " + str(q.get("category", ""))).to_lower()
			return selected_category.to_lower() in text)
	%Status.text = "%d public %s available" % [quizzes.size(),"quiz" if quizzes.size()==1 else "quizzes"] if not quizzes.is_empty() else "No public quizzes yet. Check back after a quiz is published."
	for quiz: Dictionary in quizzes:
		var card := Card.instantiate()
		%Items.add_child(card)
		card.configure(quiz)
		card.join_requested.connect(join_quiz)
		card.leaderboard_requested.connect(open_leaderboard)
func _select_category(category: String) -> void:
	selected_category = "" if selected_category == category else category
	%Status.text = "Showing %s quizzes" % selected_category if selected_category != "" else "Showing all public quizzes"
	refresh()

func _configure_home_actions() -> void:
	var buttons: Array[Button] = []
	if profile_button != null:
		_add_home_icon(profile_button, "profile")
		buttons.append(profile_button)
	if settings_button != null:
		_add_home_icon(settings_button, "gear")
		buttons.append(settings_button)
	for button: Button in buttons:
		button.add_theme_stylebox_override("normal", UITheme.box(UITheme.CREAM, UITheme.WOOD_LIGHT, 2, 10))
		button.add_theme_stylebox_override("hover", UITheme.box(UITheme.PAPER, UITheme.YELLOW_DEEP, 2, 10))
		button.add_theme_stylebox_override("pressed", UITheme.box(UITheme.CREAM_SOFT, UITheme.WOOD, 2, 10))
		button.add_theme_color_override("font_color", UITheme.INK)
		button.add_theme_color_override("font_hover_color", UITheme.INK)
		button.add_theme_color_override("font_pressed_color", UITheme.WOOD_DARK)

func _add_home_icon(button: Button, kind: String) -> void:
	button.text = ""
	var icon: Control = preload("res://scripts/ui/pixel_icons.gd").new()
	icon.kind = kind
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(icon)
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icon.offset_left = 10
	icon.offset_top = 10
	icon.offset_right = -10
	icon.offset_bottom = -10

func _show_profile_hint() -> void:
	var profile := AcceptDialog.new()
	profile.title = "Profile"
	profile.dialog_text = "Username: %s" % Nav.display_name()
	add_child(profile)
	profile.popup_centered()
	profile.confirmed.connect(profile.queue_free)

func _open_settings() -> void:
	Nav.show_screen(load("res://scripts/screens/settings_screen.gd").new())

func join_quiz(id: String) -> void:
	if busy: return
	busy = true
	%Status.text = "Adding this public quiz..."
	var reply: Dictionary = await SharingService.join_public(id)
	busy = false
	if not is_inside_tree(): return
	if not reply.get("ok",false):
		%Status.text = str(reply.get("error","Could not join. Refresh and retry."))
		return
	var picker: Control = load("res://scenes/ReviewModeSelect.tscn").instantiate()
	picker.library_id = str(reply.library_id)
	Nav.show_screen(picker)
func back() -> void:
	Nav.show_screen(load(return_scene).instantiate())
func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back()

func _apply_safe_area() -> void:
	if OS.get_name()!="Android": return
	var safe := DisplayServer.get_display_safe_area()
	var dimensions := Vector2(DisplayServer.window_get_size())
	if not safe.has_area() or dimensions.x<=0 or dimensions.y<=0: return
	var ratio := size/dimensions
	var margin: MarginContainer = $Margin
	margin.offset_left = 24+maxf(0,safe.position.x)*ratio.x
	margin.offset_right = -24-maxf(0,dimensions.x-safe.end.x)*ratio.x
	margin.offset_top = 12+maxf(0,safe.position.y)*ratio.y
	margin.offset_bottom = -12-maxf(0,dimensions.y-safe.end.y)*ratio.y

func _notification(what: int) -> void:
	if what==NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready(): back()

func open_leaderboard(id: String) -> void:
	var view: Control = load("res://scenes/PublicLeaderboard.tscn").instantiate()
	view.review_id = id
	Nav.show_screen(view)
