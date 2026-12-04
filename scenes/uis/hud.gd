class_name Hud
extends CanvasLayer

@export var progress_bar_shake_intensity: float = 3.0

var _tween: Tween

@onready var player_a_name_label: Label = %PlayerANameLabel
@onready var player_a_server_panel: Panel = %PlayerAServerPanel
@onready var player_a_score_label: Label = %PlayerAScoreLabel
@onready var player_a_progress_bar: ProgressBar = %PlayerAProgressBar
@onready var player_b_name_label: Label = %PlayerBNameLabel
@onready var player_b_server_panel: Panel = %PlayerBServerPanel
@onready var player_b_score_label: Label = %PlayerBScoreLabel
@onready var player_b_progress_bar: ProgressBar = %PlayerBProgressBar
@onready var flash_label: Label = %FlashLabel
@onready var status_label: Label = %StatusLabel


func _process(_delta: float) -> void:
	_shake_if_full(player_a_progress_bar)
	_shake_if_full(player_b_progress_bar)


func set_player_a_name(player_name: String) -> void:
	player_a_name_label.text = player_name


func set_player_b_name(player_name: String) -> void:
	player_b_name_label.text = player_name


func set_server_panel(server: Globals.TableSide) -> void:
	if server == Globals.TableSide.A:
		player_a_server_panel.modulate.a = 1.0
		player_b_server_panel.modulate.a = 0.0
	elif server == Globals.TableSide.B:
		player_a_server_panel.modulate.a = 0.0
		player_b_server_panel.modulate.a = 1.0


func set_player_a_score(score: int) -> void:
	player_a_score_label.text = str(score)


func set_player_b_score(score: int) -> void:
	player_b_score_label.text = str(score)


func reset_player_a_progress_bar() -> void:
	player_a_progress_bar.value = 0.0


func fill_player_a_progress_bar() -> void:
	player_a_progress_bar.value += 1.0


func reset_player_b_progress_bar() -> void:
	player_b_progress_bar.value = 0.0


func fill_player_b_progress_bar() -> void:
	player_b_progress_bar.value += 1.0


func set_flash_message(message: String) -> void:
	flash_label.text = message
	flash_label.modulate.a = 1.0
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(flash_label, "modulate:a", 0.0, 0.5)


func set_status_message(message: String) -> void:
	status_label.text = message


func _shake_if_full(progress_bar: ProgressBar) -> void:
	if progress_bar.value >= progress_bar.max_value:
		progress_bar.position = Vector2(
			randf_range(-progress_bar_shake_intensity, progress_bar_shake_intensity),
			randf_range(-progress_bar_shake_intensity, progress_bar_shake_intensity)
		)
	else:
		progress_bar.position = Vector2.ZERO
