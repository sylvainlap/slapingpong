class_name Menu
extends CanvasLayer

signal play_local

var _is_menu_opened: bool = false

@onready var main_menu_container: VBoxContainer = %MainMenuContainer
@onready var settings_container: VBoxContainer = %SettingsContainer
@onready var player_name_line_edit: LineEdit = %PlayerNameLineEdit
@onready var volume_slider: HSlider = %VolumeSlider
@onready var mouse_sensitivity_slider: HSlider = %MouseSensitivitySlider
@onready var difficulty_option_button: OptionButton = %DifficultyOptionButton
@onready var fullscreen_check_button: CheckButton = %FullscreenCheckButton


func _ready() -> void:
	_set_settings()
	_open_menu()
	print("menu _ready done.")


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if _is_menu_opened:
			_close_menu()
		else:
			_open_menu()
		return


func _open_menu() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	visible = true
	get_tree().paused = true
	main_menu_container.visible = true
	settings_container.visible = false
	_is_menu_opened = true


func _close_menu() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	visible = false
	get_tree().paused = false
	_is_menu_opened = false


func _open_settings() -> void:
	main_menu_container.visible = false
	settings_container.visible = true


func _close_settings() -> void:
	main_menu_container.visible = true
	settings_container.visible = false


func _apply_settings() -> void:
	Settings.player_name = player_name_line_edit.text
	Settings.volume = volume_slider.value
	Settings.mouse_sensitivity = mouse_sensitivity_slider.value
	Settings.difficulty = difficulty_option_button.selected as Settings.Difficulty
	Settings.fullscreen = fullscreen_check_button.button_pressed
	Settings.save_settings()


func _set_settings() -> void:
	player_name_line_edit.text = Settings.player_name
	volume_slider.value = Settings.volume
	mouse_sensitivity_slider.value = Settings.mouse_sensitivity
	difficulty_option_button.selected = Settings.difficulty
	fullscreen_check_button.button_pressed = Settings.fullscreen


func _on_play_local_button_pressed() -> void:
	play_local.emit()
	_close_menu()


func _on_settings_button_pressed() -> void:
	_open_settings()


func _on_quit_button_pressed() -> void:
	get_tree().quit()


func _on_apply_button_pressed() -> void:
	_apply_settings()


func _on_back_button_pressed() -> void:
	_close_settings()
