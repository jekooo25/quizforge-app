class_name MockAuth
extends Node

signal completed(ok: bool, message: String, user: Dictionary)

func sign_in(username: String, password: String) -> void:
	await get_tree().create_timer(0.25).timeout
	if username.strip_edges().is_empty() or password.is_empty():
		completed.emit(false, "Enter your username and password.", {})
		return
	var normalized := username.strip_edges().to_lower()
	var demo_name := "Player"
	if normalized == "tester1":
		demo_name = "Tester One"
	elif normalized == "tester2":
		demo_name = "Tester Two"
	completed.emit(true, "", {"id": "mock-%s" % normalized, "username": normalized, "display_name": demo_name})

func sign_up(email: String, password: String, username: String) -> void:
	await get_tree().create_timer(0.25).timeout
	if email.strip_edges().is_empty() or password.length() < 8 or username.strip_edges().is_empty():
		completed.emit(false, "Use a username, email, and a password of at least 8 characters.", {})
		return
	completed.emit(true, "Check your inbox to verify your account.", {"id": "mock-%s" % email.to_lower(), "email": email, "username": username.strip_edges()})

func sign_out() -> void:
	completed.emit(true, "", {})

func request_password_reset(_email: String) -> void:
	await get_tree().create_timer(0.25).timeout
	completed.emit(true, "If that email exists, a reset link has been sent.", {})
