class_name ProfilePaths
extends RefCounted
## Command-line profile support used by the local presentation lab.
##
## A normal launch keeps the existing user:// paths. A launch with
## `-- --profile PlayerA` maps them into user://profiles/PlayerA instead, so
## two game windows can run side by side without sharing saves or joins.

static var _parsed := false
static var _profile := ""
static var _display_name := ""


static func _parse_args() -> void:
	if _parsed:
		return
	_parsed = true
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var i := 0
	while i < args.size():
		var arg := str(args[i])
		if arg == "--profile" and i + 1 < args.size():
			_profile = _safe_component(str(args[i + 1]))
			i += 1
		elif arg.begins_with("--profile="):
			_profile = _safe_component(arg.trim_prefix("--profile="))
		elif arg == "--display-name" and i + 1 < args.size():
			_display_name = _safe_display_name(str(args[i + 1]))
			i += 1
		elif arg.begins_with("--display-name="):
			_display_name = _safe_display_name(arg.trim_prefix("--display-name="))
		i += 1


static func _safe_component(value: String) -> String:
	var out := value.strip_edges()
	for character in ["/", "\\", ":", ".."]:
		out = out.replace(character, "_")
	return out.substr(0, 40)


static func _safe_display_name(value: String) -> String:
	var out := " ".join(value.strip_edges().split(" ", false))
	return out.substr(0, 40)


static func profile_name() -> String:
	_parse_args()
	return _profile


static func display_name() -> String:
	_parse_args()
	return _display_name


static func has_profile() -> bool:
	return not profile_name().is_empty()


## Test scenes can opt into an isolated profile before they create fixtures.
## The normal app never calls this, so real user saves remain untouched.
static func use_test_profile(name: String) -> void:
	_parsed = true
	_profile = _safe_component("test-" + name + "-" + str(Time.get_ticks_usec()))
	_display_name = "Test player"


static func user_path(path: String) -> String:
	if not has_profile() or not path.begins_with("user://"):
		return path
	var relative := path.trim_prefix("user://")
	if relative.begins_with("profiles/"):
		return path
	if relative.is_empty():
		return "user://profiles/%s" % profile_name()
	return "user://profiles/%s/%s" % [profile_name(), relative]
