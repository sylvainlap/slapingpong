class_name Hud
extends CanvasLayer

var _tween: Tween

@onready var player_name_label: Label = %PlayerNameLabel
@onready var player_server_panel: Panel = %PlayerServerPanel
@onready var player_score_label: Label = %PlayerScoreLabel
@onready var ai_server_panel: Panel = %AIServerPanel
@onready var ai_score_label: Label = %AIScoreLabel
@onready var flash_label: Label = %FlashLabel
@onready var status_label: Label = %StatusLabel

# TODO: player a / player b


func set_player_name(player_name: String) -> void:
	player_name_label.text = player_name


func set_server_panel(server: Globals.TableSide) -> void:
	if server == Globals.TableSide.A:
		player_server_panel.modulate.a = 1.0
		ai_server_panel.modulate.a = 0.0
	elif server == Globals.TableSide.B:
		player_server_panel.modulate.a = 0.0
		ai_server_panel.modulate.a = 1.0


func set_player_score(score: int) -> void:
	player_score_label.text = str(score)


func set_ai_score(score: int) -> void:
	ai_score_label.text = str(score)


func set_flash_message(message: String):
	flash_label.text = message
	flash_label.modulate.a = 1.0
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(flash_label, "modulate:a", 0.0, 0.5)


func set_status_message(message: String):
	status_label.text = message
