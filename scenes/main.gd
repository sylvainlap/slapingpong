class_name Main
extends Node3D

enum State { SERVE, PLAY, POINT, GAMEOVER }

const FAULT_PROBABILITIES := {
	# OUT, NET
	Globals.Shot.NORMAL: [0.05, 0.05],
	Globals.Shot.SMASH: [0.3, 0.1],
	Globals.Shot.DROP: [0.1, 0.3],
}

@export var points_to_win: int = 11
@export var serve_ball_height: float = 0.25
@export var serve_flight_time: float = 0.95
@export var ai_serve_timer: float = 1.2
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
var _last_hitter: Globals.TableSide = Globals.TableSide.NONE
var _has_served_bounced: bool = false
var _has_bounced: bool = false
var _hit_count: int = 0
var _player_a_score: int = 0:
	set(value):
		_player_a_score = value
		hud.set_player_score(_player_a_score)
var _player_b_score: int = 0:
	set(value):
		_player_b_score = value
		hud.set_ai_score(_player_b_score)
var _camera_shake: float = 0.0
var _mouse_motion: Vector2 = Vector2.ZERO
var _paddle_a_target_position: Vector3 = Vector3.ZERO
var _paddle_b_target_position: Vector3 = Vector3.ZERO
var _ai_positioning_error: float = 0.0

@onready var camera_3d: Camera3D = $Camera3D
@onready var paddle_a: Paddle = $PaddleA
@onready var paddle_b: Paddle = $PaddleB
@onready var ball: Ball = $Ball
@onready var score_audio_stream_player_3d: AudioStreamPlayer3D = $ScoreAudioStreamPlayer3D
@onready var hud: Hud = $Hud
@onready var menu: Menu = $Menu


func _ready() -> void:
	menu.play_local.connect(_on_play_local)
	Settings.player_name_updated.connect(_on_player_name_updated)
	Settings.difficulty_updated.connect(_on_difficulty_updated)
	_on_player_name_updated(Settings.player_name)
	_on_difficulty_updated(Settings.difficulty)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_mouse_motion += event.screen_relative


func _physics_process(delta: float) -> void:
	_update_paddle_a(delta)
	_update_paddle_b(delta)

	match _state:
		State.SERVE:
			_serve_state(delta)
		State.PLAY:
			_play_state(delta)
		State.POINT:
			_point_state(delta)
		State.GAMEOVER:
			_game_over_state(delta)

	_update_visuals(delta)


func _set_difficulty(difficulty: Settings.Difficulty) -> void:
	match difficulty:
		Settings.Difficulty.EASY:
			paddle_a.hitbox_width = 0.6
			ai_serve_timer = 1.8
			paddle_b.speed = 1.0
		Settings.Difficulty.NORMAL:
			paddle_a.hitbox_width = 0.4
			ai_serve_timer = 1.2
			paddle_b.speed = 2.0
		Settings.Difficulty.DIFFICULT:
			paddle_a.hitbox_width = 0.2
			ai_serve_timer = 0.8
			paddle_b.speed = 4.0


func _start_new_game() -> void:
	_player_a_score = 0
	_player_b_score = 0
	_server = Globals.TableSide.A
	paddle_a.position = Vector3(0.0, paddle_a.y, paddle_a.depth_max * paddle_a.table_side)
	paddle_b.position = Vector3(0.0, paddle_b.y, paddle_b.depth_max * paddle_b.table_side)
	_reset_serve()


func _reset_serve() -> void:
	_state = State.SERVE
	_last_hitter = Globals.TableSide.NONE
	_has_served_bounced = false
	_has_bounced = false
	_hit_count = 0
	ball.velocity = Vector3.ZERO

	if _server == Globals.local_side:
		_status_message = "Clic pour servir\nSouris pour bouger\nSmash : clic gauche\nAmorti : clic droit"
	else:
		_status_message = "L'autre sert..."
		_timer = ai_serve_timer


func _serve_state(delta: float) -> void:
	if _server == Globals.TableSide.A:
		ball.position = paddle_a.position + Vector3(0.0, serve_ball_height, 0.0)
		if _is_click_just_pressed():
			_launch_serve(paddle_a)
	elif _server == Globals.TableSide.B:
		ball.position = paddle_b.position + Vector3(0.0, serve_ball_height, 0.0)
		_timer -= delta
		if _timer <= 0.0:
			_launch_serve(paddle_b)


func _launch_serve(paddle: Paddle) -> void:
	_status_message = ""

	ball.reset_speed()

	var target_x: float = randf_range(-0.5, 0.5)
	var target_direction: float = Globals.opponent(paddle.table_side)
	ball.velocity = Vector3(
		(target_x - paddle.position.x) / serve_flight_time, 0.0, target_direction * ball.speed
	)

	paddle.swing(Globals.Shot.NORMAL)

	_last_hitter = paddle.table_side
	_state = State.PLAY


# TODO: move to a mouse controller
func _is_click_just_pressed() -> bool:
	return Input.is_action_just_pressed("smash")


# TODO: move to a mouse controller
func _is_smash_requested() -> bool:
	return Input.is_action_pressed("smash")


# TODO: move to a mouse controller
func _is_drop_requested() -> bool:
	return Input.is_action_pressed("drop")


func _play_state(delta: float) -> void:
	ball.move(delta)

	# net
	if ball.hits_net():
		_end_point(-_last_hitter, "Filet !")
		return

	# bounced
	var bounced: Globals.TableSide = ball.bounce()
	if bounced != Globals.TableSide.NONE:
		if bounced == _last_hitter:
			if not _has_served_bounced:
				_has_served_bounced = true
			else:
				_end_point(-_last_hitter, "Faute !")
		elif _has_bounced:
			_end_point(_last_hitter, "Faute !")
		else:
			_has_bounced = true
		return

	# out
	if ball.is_out():
		if _has_bounced:
			_end_point(_last_hitter, "Dehors !")
		else:
			_end_point(-_last_hitter, "Dehors !")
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


# TODO: move to a mouse / AI controller
func _choose_shot(table_side: int) -> Globals.Shot:
	if table_side == Globals.TableSide.A:
		if _is_smash_requested():
			return Globals.Shot.SMASH
		if _is_drop_requested():
			return Globals.Shot.DROP
	elif table_side == Globals.TableSide.B:
		var dice: float = randf()
		if ball.position.y > 0.25 and dice < 0.15:
			return Globals.Shot.SMASH
		if _hit_count >= 1 and dice > 0.85:
			return Globals.Shot.DROP

	return Globals.Shot.NORMAL


func _end_point(winner: Globals.TableSide, reason: String = "") -> void:
	if _state != State.PLAY:
		return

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


# TODO: make the ball explode ?
func _let_ball_fall(delta: float) -> void:
	ball.move(delta)
	ball.bounce()


func _point_state(delta: float) -> void:
	_let_ball_fall(delta)
	_timer -= delta
	if _timer <= 0.0:
		_update_server()
		_reset_serve()


func _game_over_state(delta: float) -> void:
	_let_ball_fall(delta)
	if _is_click_just_pressed():
		_start_new_game()


func _update_server() -> void:
	var total: int = _player_a_score + _player_b_score
	var is_deuce_phase: bool = _player_a_score >= 10 and _player_b_score >= 10
	if is_deuce_phase or total % 2 == 0:
		_server = -_server as Globals.TableSide


# TODO: move to a mouse controller
func _update_paddle_a(delta: float) -> void:
	_paddle_a_target_position.x += _mouse_motion.x * Settings.mouse_sensitivity
	_paddle_a_target_position.z += _mouse_motion.y * Settings.mouse_sensitivity
	_mouse_motion = Vector2.ZERO

	if _state == State.SERVE and _server == Globals.TableSide.A:
		_paddle_a_target_position.z = paddle_a.depth_max * paddle_a.table_side

	_paddle_a_target_position = paddle_a.clamp_to_zone(_paddle_a_target_position)

	paddle_a.move(_paddle_a_target_position, delta)


# TODO: move to a AI controller
func _update_paddle_b(delta: float) -> void:
	_paddle_b_target_position.x = 0.0
	_paddle_b_target_position.z = paddle_b.depth_max * paddle_b.table_side

	if _state == State.PLAY and ball.velocity.z < 0.0 and _last_hitter == Globals.TableSide.A:
		var interception: Vector2 = _predict_ai_interception()
		_paddle_b_target_position.x = interception.x + _ai_positioning_error
		_paddle_b_target_position.z = interception.y
	elif _state == State.SERVE and _server == Globals.TableSide.B:
		_paddle_b_target_position.x = ball.position.x

	paddle_b.move(_paddle_b_target_position, delta)


func _update_visuals(delta: float) -> void:
	camera_3d.position.x = lerpf(camera_3d.position.x, ball.position.x * 0.15, delta * 2.0)
	camera_3d.look_at(Vector3(0, 0.05, 0))

	camera_3d.h_offset = randf_range(-_camera_shake, _camera_shake)
	camera_3d.v_offset = randf_range(-_camera_shake, _camera_shake)
	_camera_shake = move_toward(_camera_shake, 0.0, delta * 0.2)


func _on_play_local() -> void:
	_start_new_game()


func _on_player_name_updated(player_name: String) -> void:
	hud.set_player_name(player_name)


func _on_difficulty_updated(difficulty: Settings.Difficulty) -> void:
	_set_difficulty(difficulty)


func _choose_outcome(shot: Globals.Shot) -> Globals.Outcome:
	var outcome: Globals.Outcome = Globals.Outcome.IN
	var dice: float = randf()
	var out_probability: float = FAULT_PROBABILITIES[shot][0]
	var net_probability: float = FAULT_PROBABILITIES[shot][1]

	if dice < out_probability:
		outcome = Globals.Outcome.OUT
	elif dice < out_probability + net_probability:
		outcome = Globals.Outcome.NET

	return outcome


func _try_hit_ball(paddle: Paddle) -> void:
	if _has_bounced and paddle.is_in_reach(ball.position):
		var shot: Globals.Shot = _choose_shot(paddle.table_side)

		var hit_offset_ratio: float = (
			(ball.position.x - paddle.position.x) / (paddle.hitbox_width / 2.0)
		)
		var target: Vector3 = Vector3.ZERO

		var outcome: Globals.Outcome = _choose_outcome(shot)

		ball.apply_speed_multiplier(shot)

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

		_hit_count += 1
		_last_hitter = paddle.table_side
		_has_bounced = false

		paddle.swing(shot)

		match outcome:
			Globals.Outcome.IN:
				ball.aim_over_net(target)
			Globals.Outcome.OUT:
				target.z = (Table.HALF_LENGTH + 0.4) * Globals.opponent(paddle.table_side)
				ball.aim_over_net(target)
			Globals.Outcome.NET:
				ball.aim_into_net(target)


# TODO: move to a AI controller
func _predict_ai_interception() -> Vector2:
	#if paddle.table_side == Globals.TableSide.A:
	#	_ai_positioning_error = randf_range(-0.12, 0.12)
	var predicted_position: Vector3 = ball.position
	var predicted_velocity: Vector3 = ball.velocity
	var has_bounced: bool = _has_bounced
	var step: float = 1.0 / 60.0
	var best_interception: Vector2 = Vector2(predicted_position.x, -paddle_b.depth_max)

	for i in 180:
		predicted_velocity.y += ball.gravity * step
		predicted_position += predicted_velocity * step

		if ball.is_landing_on_table(predicted_position, predicted_velocity):
			predicted_position.y = ball.RADIUS
			predicted_velocity.y = -predicted_velocity.y * ball.bounce_restitution
			predicted_velocity.x *= ball.bounce_damping
			predicted_velocity.z *= ball.bounce_damping
			if predicted_position.z < 0.0:
				if has_bounced:
					break  # second rebond : trop tard
				has_bounced = true
				#if _is_drop:
				#	predicted_velocity.z *= 0.45
				#	predicted_velocity.y *= 0.85

		var is_reachable: bool = (
			has_bounced
			and predicted_position.y >= 0.0
			and predicted_position.y <= 0.5
			and predicted_position.z < -0.25
		)
		if is_reachable:
			best_interception = Vector2(
				predicted_position.x,
				clampf(predicted_position.z, -paddle_b.depth_max, -paddle_b.depth_min)
			)
			if predicted_position.z <= -1.3:
				return best_interception

		if predicted_position.z < -2.4 or predicted_position.y < -0.5:
			break
	return best_interception
