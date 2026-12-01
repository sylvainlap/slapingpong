extends Node

signal player_name_updated(player_name: String)
signal difficulty_updated(difficulty: Difficulty)

enum Difficulty {
	EASY,
	NORMAL,
	DIFFICULT,
}

const SETTINGS_FILE_PATH := "user://settings.cfg"

var player_name: String = "":
	set(value):
		player_name = value
		player_name_updated.emit(player_name)
var volume: float = 0.8:
	set(value):
		volume = value
		AudioServer.set_bus_volume_db(0, linear_to_db(volume))
var mouse_sensitivity: float = 0.002:
	set(value):
		mouse_sensitivity = value
var difficulty: Difficulty = Difficulty.NORMAL:
	set(value):
		difficulty = value
		difficulty_updated.emit(difficulty)
var fullscreen: bool = false:
	set(value):
		fullscreen = value
		if fullscreen:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		else:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)


func _ready() -> void:
	load_settings()


func save_settings() -> void:
	var config_file := ConfigFile.new()
	
	config_file.set_value("settings", "player_name", player_name)
	config_file.set_value("settings", "volume", volume)
	config_file.set_value("settings", "mouse_sensitivity", mouse_sensitivity)
	config_file.set_value("settings", "difficulty", difficulty)
	config_file.set_value("settings", "fullscreen", fullscreen)
	
	config_file.save(SETTINGS_FILE_PATH)


func load_settings() -> void:
	var config_file := ConfigFile.new()

	var err: Error = config_file.load(SETTINGS_FILE_PATH)
	
	if err != OK:
		return

	player_name = config_file.get_value("settings", "player_name", player_name)
	volume = config_file.get_value("settings", "volume", volume)
	mouse_sensitivity = config_file.get_value("settings", "mouse_sensitivity", mouse_sensitivity)
	difficulty = config_file.get_value("settings", "difficulty", difficulty)
	fullscreen = config_file.get_value("settings", "fullscreen", fullscreen)
