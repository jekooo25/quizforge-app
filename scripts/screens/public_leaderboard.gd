extends Control
@export var review_id:=""
@export var return_scene := "res://scenes/PublicQuizzes.tscn"
const Entry:=preload("res://scenes/LeaderboardEntry.tscn")
const MOCK_ROWS := [
	{"rank": 1, "username": "Maya Santos", "correct": 50, "answered": 50},
	{"rank": 2, "username": "Ethan Rivera", "correct": 47, "answered": 50},
	{"rank": 3, "username": "Lia Navarro", "correct": 42, "answered": 50},
]

@onready var profile_button: Button = %ProfileButton
@onready var settings_button: Button = %SettingsButton

func _ready() -> void:
	resized.connect(_apply_safe_area)
	_apply_safe_area.call_deferred()
	%Back.pressed.connect(_back)
	profile_button.pressed.connect(_show_profile_hint)
	settings_button.pressed.connect(_open_settings)
	_configure_home_actions()
	%Refresh.visible = false
	%QuizTitle.visible = false
	%Status.visible = false
	_show_mock_board()
func refresh() -> void:
	_show_mock_board()

func _show_mock_board() -> void:
	for child in %Entries.get_children():%Entries.remove_child(child);child.queue_free()
	%Title.text = "Quiz leaderboard"
	for row: Dictionary in MOCK_ROWS:
		var entry:=Entry.instantiate();%Entries.add_child(entry);entry.configure(row)

func _back() -> void:
	Nav.call_deferred("show_screen", load(return_scene).instantiate())

func _configure_home_actions() -> void:
	_add_home_icon(profile_button, "profile")
	_add_home_icon(settings_button, "gear")
	for button: Button in [profile_button, settings_button]:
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

func _apply_safe_area() -> void:
	if OS.get_name()!="Android":return
	var safe:=DisplayServer.get_display_safe_area()
	var dimensions:=Vector2(DisplayServer.window_get_size())
	if not safe.has_area() or dimensions.x<=0 or dimensions.y<=0:return
	var ratio:=size/dimensions
	var margin: MarginContainer=$Margin
	margin.offset_left=24+maxf(0,safe.position.x)*ratio.x
	margin.offset_right=-24-maxf(0,dimensions.x-safe.end.x)*ratio.x
	margin.offset_top=12+maxf(0,safe.position.y)*ratio.y
	margin.offset_bottom=-12-maxf(0,dimensions.y-safe.end.y)*ratio.y

func _notification(what: int) -> void:
	if what==NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():_back()
