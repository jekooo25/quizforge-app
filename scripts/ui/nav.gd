extends CanvasLayer
## Screen router. Holds the signed-up profile and swaps screens.

signal screen_changed(screen_name: String)

const SAVE_PATH := "user://quizforge_save.json"

## The server address is kept out of normal profiles; it remains available only
## through the hidden developer menu for local testing.
## The number itself lives in SaveManager.VERSIONS so the writer and the reader
## can never disagree about which version they are producing.
func profile_version() -> int:
	return int(SaveManager.VERSIONS["profile"])

var user := {
	"username": "",
	"display_name": "",
	"user_id": "",
	"first_name": "",
	"middle_initial": "",
	"last_name": "",
	"suffix": "",
	"email": "",
	"password": "",
	"server_url": "",
}

var encounter_ready := false
var encounter_title := ""
var encounter_questions: Array = []

var _host: Control
var _current: Control


func _ready() -> void:
	load_profile()
	_apply_profile_identity()
	_ensure_install_identity()
	# the sliders are only a store; the buses need setting before anything plays
	AudioMixer.apply(user)
	layer = 0
	_host = Control.new()
	_host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_host)


func load_profile() -> void:
	## Reads what save_profile() wrote, so a server address or a finished
	## account survives a restart. A missing file is ordinary; a damaged one is
	## reported by SaveManager and leaves the defaults in place instead of
	## crashing on startup.
	var result: Dictionary = SaveManager.read_json(SAVE_PATH, "profile")
	if not result["ok"]:
		if result["status"] == SaveManager.STATUS_CORRUPT:
			push_warning("Quizforge: the profile save could not be read; starting fresh")
		return

	var parsed = result["data"]
	if typeof(parsed) != TYPE_DICTIONARY:
		return

	var saved = parsed.get("user", {})
	# the version the file arrived as, before SaveManager migrated it
	var saved_version := int(result.get("from_version", result["version"]))
	if typeof(saved) == TYPE_DICTIONARY:
		for key in saved:
			# never restore a password from disk, even an old save that had one
			if key != "password" and user.has(key):
				user[key] = saved[key]
	user["profile_version"] = profile_version()
	if saved_version < profile_version():
		# Older builds let a player type a server address; that is not a preference worth
		# carrying forward, so the build default takes over from here on
		user["server_url"] = ""
	encounter_ready = bool(parsed.get("encounter_ready", false))
	encounter_title = str(parsed.get("encounter_title", ""))


func _apply_profile_identity() -> void:
	if not ProfilePaths.has_profile():
		return
	var identity_path := "user://profile_identity.json"
	var identity_result: Dictionary = SaveManager.read_json(identity_path, "profile_identity")
	var identity: Dictionary = {}
	if identity_result.get("ok", false) and identity_result.get("data") is Dictionary:
		identity = identity_result.get("data", {})
	var user_id := str(identity.get("user_id", "")).strip_edges()
	if user_id.is_empty():
		user_id = "test-%s-%s" % [ProfilePaths.profile_name().to_lower(), str(Time.get_ticks_usec())]
		SaveManager.write_json(identity_path, {"version": 1, "user_id": user_id}, "profile_identity")
	user["user_id"] = user_id
	var chosen_name := ProfilePaths.display_name()
	if not chosen_name.is_empty():
		user["username"] = chosen_name
		user["display_name"] = chosen_name


func _ensure_install_identity() -> void:
	# Test-lab profiles already get their own identity in _apply_profile_identity.
	# A normal install keeps one generated ID in its profile folder so renaming
	# the local display name does not create a second leaderboard player.
	if ProfilePaths.has_profile():
		return
	var identity_path := "user://quizforge_identity.json"
	var identity_result: Dictionary = SaveManager.read_json(identity_path, "install_identity")
	var identity: Dictionary = {}
	if identity_result.get("ok", false) and identity_result.get("data") is Dictionary:
		identity = identity_result.get("data", {})
	var user_id := str(identity.get("user_id", "")).strip_edges()
	if user_id.is_empty():
		var seed := "%s-%s-%s" % [str(Time.get_unix_time_from_system()), str(Time.get_ticks_usec()), str(randi())]
		user_id = "install-%s" % seed.md5_text().substr(0, 20)
		SaveManager.write_json(identity_path, {"version": 1, "user_id": user_id}, "install_identity")
	user["user_id"] = user_id


func start() -> void:
	show_screen(preload("res://scenes/TitleScreen.tscn").instantiate())


func show_screen(screen: Control) -> void:
	if _current != null and is_instance_valid(_current):
		if _current.get_parent() == _host:
			_host.remove_child(_current)
		_current.queue_free()
	_current = screen
	_host.add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen_changed.emit(screen.scene_file_path if screen.scene_file_path != "" else screen.get_script().resource_path)


# ------------------------------------------------------------------ profile

func display_name() -> String:
	var parts: Array[String] = []
	for key in ["first_name", "middle_initial", "last_name"]:
		var v: String = str(user.get(key, "")).strip_edges()
		if v != "":
			parts.append(v if key != "middle_initial" else v.substr(0, 1).to_upper() + ".")
	var suffix: String = str(user.get("suffix", "")).strip_edges()
	if suffix != "":
		parts.append(suffix)
	if parts.is_empty():
		var username := str(user.get("username", "")).strip_edges()
		if not username.is_empty():
			return username
		return "Player"
	return " ".join(parts)


func save_profile() -> void:
	# The password stays in memory only; a profile file is not a safe place for it.
	var safe_user := user.duplicate()
	safe_user.erase("password")
	var data := {
		"profile_version": profile_version(),
		"user": safe_user,
		"encounter_ready": encounter_ready,
		"encounter_title": encounter_title,
		"saved_at": Time.get_datetime_string_from_system(),
	}
	if not SaveManager.write_json(SAVE_PATH, data, "profile"):
		push_warning("could not write save file")


func has_save() -> bool:
	return FileAccess.file_exists(ProfilePaths.user_path(SAVE_PATH))
