extends Node

const Mock: Script = preload("res://scripts/auth/mock_auth.gd")
var _provider: MockAuth

func _ready() -> void:
	_provider = Mock.new()
	add_child(_provider)

func sign_in(username: String, password: String) -> void:
	_provider.sign_in(username, password)

func sign_up(email: String, password: String, username: String) -> void:
	_provider.sign_up(email, password, username)

func sign_out() -> void:
	_provider.sign_out()

func request_password_reset(email: String) -> void:
	_provider.request_password_reset(email)
