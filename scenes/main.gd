class_name Main
extends Node3D

enum State { SERVE, PLAY, POINT, GAMEOVER }

@export var points_to_win: int = 11
@export var serve_ball_height: float = 0.25
@export var camera_shake_intensity: float = 0.03

var _state: State = State.SERVE
var _server: Globals.TableSide = Globals.TableSide.A:
	set(value):
		_server = value
		hud.set_server_panel(_server)
var _timer: float = 0.0
var _status_message: String = "":
	set(value):
		_status_message = value
		hud.set_status_message(_status_message)
var _flash_message: String = "":
	set(value):
		_flash_message = value
		hud.set_flash_message(_flash_message)
var _player_a_score: int = 0:
	set(value):
		_player_a_score = value
		hud.set_player_a_score(_player_a_score)
var _player_b_score: int = 0:
	set(value):
		_player_b_score = value
		hud.set_player_b_score(_player_b_score)
var _camera_shake: float = 0.0

@onready var camera_3d: Camera3D = $Camera3D
@onready var paddle_a: Paddle = $PaddleA
@onready var paddle_b: Paddle = $PaddleB
@onready var ball: Ball = $Ball
@onready var score_audio_stream_player_3d: AudioStreamPlayer3D = $ScoreAudioStreamPlayer3D
@onready var hud: Hud = $Hud
@onready var menu: Menu = $Menu
@onready var mouse_controller: MouseController = $Controllers/MouseController
@onready var ai_controller: AIController = $Controllers/AIController


func _ready() -> void:
	menu.play_local.connect(_on_play_local)
	Settings.player_name_updated.connect(_on_player_name_updated)
	Settings.difficulty_updated.connect(_on_difficulty_updated)
	_on_player_name_updated(Settings.player_name)
	_on_difficulty_updated(Settings.difficulty)


func _physics_process(delta: float) -> void:
	_update_paddle_a(delta)
	_update_paddle_b(delta)
	_update_camera(delta)

	match _state:
		State.SERVE:
			_serve_state(delta)
		State.PLAY:
			_play_state(delta)
		State.POINT:
			_point_state(delta)
		State.GAMEOVER:
			_game_over_state(delta)


func _set_difficulty(difficulty: Globals.Difficulty) -> void:
	mouse_controller.apply_difficulty(difficulty)
	ai_controller.apply_difficulty(difficulty)


func _start_new_game() -> void:
	# TODO: have a Player class, with score, name, progress... ?
	_player_a_score = 0
	_player_b_score = 0
	# TODO: reset progress bar at each point ?
	hud.reset_player_a_progress_bar()
	hud.reset_player_b_progress_bar()
	# TODO: make a coin toss
	_server = Globals.TableSide.A
	paddle_a.position = Vector3(0.0, paddle_a.y, paddle_a.depth_max * paddle_a.table_side)
	paddle_b.position = Vector3(0.0, paddle_b.y, paddle_b.depth_max * paddle_b.table_side)
	_reset_serve()


func _reset_serve() -> void:
	_state = State.SERVE
	ball.reset_bounce()
	ball.respawn()

	if _server == Globals.local_side:
		_status_message = "Clic pour servir\nSouris pour bouger\nSmash : clic gauche\nAmorti : clic droit"
	else:
		_status_message = "L'autre sert..."


func _serve_state(delta: float) -> void:
	if _server == Globals.TableSide.A:
		ball.position = paddle_a.position + Vector3(0.0, serve_ball_height, 0.0)
		if mouse_controller.is_serve_requested(delta):
			_launch_serve(paddle_a)
	elif _server == Globals.TableSide.B:
		ball.position = paddle_b.position + Vector3(0.0, serve_ball_height, 0.0)
		if ai_controller.is_serve_requested(delta):
			_launch_serve(paddle_b)


func _launch_serve(paddle: Paddle) -> void:
	_status_message = ""

	var target_x: float = clampf(
		paddle.position.x + randf_range(-0.1, 0.1),
		-Table.HALF_WIDTH + 0.15,
		Table.HALF_WIDTH - 0.15
	)
	var target_z: float = randf_range(0.68, 0.72) * paddle.table_side
	var target: Vector3 = Vector3(target_x, Ball.RADIUS, target_z)
	ball.aim_serve(target)

	paddle.swing(Globals.Shot.NORMAL)

	ball.last_hitter_side = paddle.table_side
	_state = State.PLAY


func _play_state(delta: float) -> void:
	ball.move(delta)

	# net
	if ball.hits_net():
		_end_point(Globals.opponent(ball.last_hitter_side), "Filet !")
		return

	# bounced
	var bounced: Globals.TableSide = ball.bounce()
	if bounced != Globals.TableSide.NONE:
		if ball.bounce_count > 1 or (bounced == ball.last_hitter_side and ball.hit_count > 0):
			_end_point(Globals.opponent(bounced), "Faute !")
		return

	# out
	if ball.is_out():
		if ball.last_bounce_side == Globals.opponent(ball.last_hitter_side):
			_end_point(ball.last_hitter_side, "Raté !")
		else:
			_end_point(Globals.opponent(ball.last_hitter_side), "Dehors !")
		return

	# shot
	if (
		ball.velocity.z > 0.0
		and ball.previous_position.z < paddle_a.previous_position.z
		and ball.position.z >= paddle_a.position.z
	):
		_try_hit_ball(paddle_a)
	elif (
		ball.velocity.z < 0.0
		and ball.previous_position.z > paddle_b.previous_position.z
		and ball.position.z <= paddle_b.position.z
	):
		_try_hit_ball(paddle_b)


func _choose_shot(table_side: Globals.TableSide) -> Globals.Shot:
	if table_side == Globals.TableSide.A:
		return mouse_controller.choose_shot()
	if table_side == Globals.TableSide.B:
		return ai_controller.choose_shot()

	return Globals.Shot.NORMAL


func _end_point(winner: Globals.TableSide, reason: String = "") -> void:
	if _state != State.PLAY:
		return

	ball.explode()

	if winner == Globals.TableSide.A:
		_player_a_score += 1
	elif winner == Globals.TableSide.B:
		_player_b_score += 1

	_state = State.POINT
	_timer = 2.0
	score_audio_stream_player_3d.play()

	var result_text: String = (
		"Point pour toi !" if winner == Globals.TableSide.A else "Point pour l'IA"
	)
	_status_message = (reason + "\n" if reason != "" else "") + result_text

	var has_reached_target: bool = (
		_player_a_score >= points_to_win or _player_b_score >= points_to_win
	)
	if has_reached_target and absi(_player_a_score - _player_b_score) >= 2:
		_state = State.GAMEOVER
		_status_message = (
			("Victoire !" if _player_a_score > _player_b_score else "Défaite...")
			+ "\nClic pour rejouer"
		)


func _point_state(delta: float) -> void:
	_timer -= delta
	if _timer <= 0.0:
		_update_server()
		_reset_serve()


func _game_over_state(_delta: float) -> void:
	if Input.is_action_just_pressed("smash"):
		_start_new_game()


func _update_server() -> void:
	var total: int = _player_a_score + _player_b_score
	var is_deuce_phase: bool = _player_a_score >= 10 and _player_b_score >= 10
	if is_deuce_phase or total % 2 == 0:
		_server = -_server as Globals.TableSide


func _update_paddle_a(delta: float) -> void:
	var is_serving: bool = _state == State.SERVE and _server == paddle_a.table_side
	var target_position: Vector3 = mouse_controller.get_target_position(is_serving, ball)
	paddle_a.move(target_position, delta)


func _update_paddle_b(delta: float) -> void:
	var is_serving: bool = _state == State.SERVE and _server == paddle_b.table_side
	var target_position: Vector3 = ai_controller.get_target_position(is_serving, ball)
	paddle_b.move(target_position, delta)


# TODO: move in camera.gd ?
func _update_camera(delta: float) -> void:
	camera_3d.position.x = lerpf(camera_3d.position.x, ball.position.x * 0.15, delta * 2.0)
	camera_3d.look_at(Vector3(0, 0.05, 0))

	camera_3d.h_offset = randf_range(-_camera_shake, _camera_shake)
	camera_3d.v_offset = randf_range(-_camera_shake, _camera_shake)
	_camera_shake = move_toward(_camera_shake, 0.0, delta * 0.2)


func _try_hit_ball(paddle: Paddle) -> void:
	if ball.last_bounce_side == paddle.table_side and paddle.is_in_reach(ball.position):
		var shot: Globals.Shot = _choose_shot(paddle.table_side)

		var hit_offset_ratio: float = (
			(ball.position.x - paddle.position.x) / (paddle.hitbox_width / 2.0)
		)
		var target: Vector3 = Vector3.ZERO

		var outcome: Globals.Outcome = _choose_outcome(shot)

		print("shot: " + str(shot))

		match shot:
			Globals.Shot.NORMAL:
				var target_x: float = clampf(
					paddle.position.x + hit_offset_ratio * 0.5 + paddle.velocity.x * 0.15, -0.6, 0.6
				)
				var target_z: float = randf_range(0.4, 0.9) * Globals.opponent(paddle.table_side)
				target = Vector3(target_x, 0.0, target_z)
			Globals.Shot.DROP:
				var target_x: float = clampf(paddle.position.x + hit_offset_ratio * 0.3, -0.5, 0.5)
				var target_z: float = randf_range(0.2, 0.4) * Globals.opponent(paddle.table_side)
				target = Vector3(target_x, 0.0, target_z)
				_flash_message = "Amorti..."
			Globals.Shot.SMASH:
				var target_x: float = clampf(
					paddle.position.x + hit_offset_ratio * 0.7 + paddle.velocity.x * 0.25, -0.7, 0.7
				)
				var target_z: float = randf_range(0.9, 1.2) * Globals.opponent(paddle.table_side)
				target = Vector3(target_x, 0.0, target_z)
				_flash_message = "Smash !"
				_camera_shake = camera_shake_intensity

		ball.hit_count += 1
		ball.last_hitter_side = paddle.table_side

		if ball.last_hitter_side == Globals.TableSide.A:
			hud.fill_player_a_progress_bar()
		elif ball.last_hitter_side == Globals.TableSide.B:
			hud.fill_player_b_progress_bar()

		ball.reset_bounce()

		paddle.swing(shot)

		match outcome:
			Globals.Outcome.IN:
				ball.aim_over_net(target, Globals.NET_MARGINS[shot])
			# TODO: OUT_LEFT, OUT_RIGHT, OUT_DEPTH ?
			Globals.Outcome.OUT:
				target.z = (Table.HALF_LENGTH + 0.4) * Globals.opponent(paddle.table_side)
				ball.aim_over_net(target, Globals.NET_MARGINS[shot])
			Globals.Outcome.NET:
				ball.aim_into_net(target)


func _choose_outcome(shot: Globals.Shot) -> Globals.Outcome:
	var outcome: Globals.Outcome = Globals.Outcome.IN
	var dice: float = randf()
	var out_probability: float = Globals.FAULT_PROBABILITIES[shot][0]
	var net_probability: float = Globals.FAULT_PROBABILITIES[shot][1]

	if dice < out_probability:
		outcome = Globals.Outcome.OUT
	elif dice < out_probability + net_probability:
		outcome = Globals.Outcome.NET

	print("outcome: " + str(outcome))
	return outcome


func _on_play_local() -> void:
	_start_new_game()


func _on_player_name_updated(player_name: String) -> void:
	hud.set_player_a_name(player_name)


func _on_difficulty_updated(difficulty: Globals.Difficulty) -> void:
	_set_difficulty(difficulty)
