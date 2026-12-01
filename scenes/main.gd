# TODO: use LimboAI
# TODO: la rotation de la raquette au shot n'est pas bonne

class_name Main
extends Node3D

enum State { SERVE, PLAY, POINT, GAMEOVER }
enum Shot { NORMAL, SMASH, DROP }

const PADDLE_HIT_HALF_WIDTH: float = 0.24
const PADDLE_HIT_MIN_HEIGHT: float = -0.1
const PADDLE_HIT_MAX_HEIGHT: float = 0.55

@export_category("Paddle")
@export var paddle_x_min: float = -1.0
@export var paddle_x_max: float = 1.0
@export var paddle_y: float = 0.2
@export var paddle_z_min: float = 0.3
@export var paddle_z_max: float = 1.7
@export_category("Serve and Play")
@export var points_to_win: int = 11
@export var serve_ball_height: float = 0.45
@export var serve_speed: float = 2.9
@export var shot_speed: float = 3.4
@export var smash_speed: float = 6.2
@export var drop_speed: float = 2.3
@export var smash_low_ball_miss_probability: float = 0.4
@export var smash_miss_probability: float = 0.06
@export var drop_back_penalty: float = 0.2
@export var drop_streak_penalty: float = 0.12
@export_category("AI")
@export var ai_serve_timer: float = 1.2
@export var ai_speed: float = 1.7
@export var ai_forward_speed: float = 1.7
@export var ai_paddle_z_min: float = 0.5
@export var ai_miss_probability: float = 0.12
@export_category("Mouse and Camera")
@export var mouse_responsiveness: float = 30.0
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
var _is_drop: bool = false
var _consecutive_player_drops: int = 0
var _paddle_a_target_x: float = 0.0
var _paddle_a_x: float = 0.0
var _paddle_a_velocity_x: float = 0.0
var _paddle_a_target_z: float = paddle_z_max
var _paddle_a_z: float = paddle_z_max
var _previous_paddle_a_z: float = 0.0
var _player_a_score: int = 0:
	set(value):
		_player_a_score = value
		hud.set_player_score(_player_a_score)
var _paddle_b_target_x: float = 0.0
var _paddle_b_x: float = 0.0
var _paddle_b_velocity_x: float = 0.0
var _paddle_b_target_z: float = -paddle_z_max
var _paddle_b_z: float = 0.0
var _previous_paddle_b_z: float = 0.0
var _player_b_score: int = 0:
	set(value):
		_player_b_score = value
		hud.set_ai_score(_player_b_score)
var _camera_shake: float = 0.0
var _mouse_motion: Vector2 = Vector2.ZERO
var _ai_positioning_error: float = 0.0

@onready var camera_3d: Camera3D = $Camera3D
@onready var paddle_a: Node3D = $PaddleA
@onready var paddle_b: Node3D = $PaddleB
@onready var ball: Ball = $Ball
@onready var hit_player: AudioStreamPlayer3D = $Sfx/HitPlayer
@onready var bounce_player: AudioStreamPlayer3D = $Sfx/BouncePlayer
@onready var score_player: AudioStreamPlayer3D = $Sfx/ScorePlayer
@onready var net_player: AudioStreamPlayer3D = $Sfx/NetPlayer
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
	_update_player_paddle(delta)
	_update_ai_paddle(delta)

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
			ai_serve_timer = 1.8
			ai_speed = 1.3
			ai_forward_speed = 1.2
			ai_miss_probability = 0.22
		Settings.Difficulty.NORMAL:
			ai_serve_timer = 1.2
			ai_speed = 1.7
			ai_forward_speed = 1.7
			ai_miss_probability = 0.12
		Settings.Difficulty.DIFFICULT:
			ai_serve_timer = 0.8
			ai_speed = 2.2
			ai_forward_speed = 2.2
			ai_miss_probability = 0.05


func _start_new_game() -> void:
	_player_a_score = 0
	_player_b_score = 0
	_server = Globals.TableSide.A
	_paddle_a_x = 0.0
	_paddle_a_z = paddle_z_max * Globals.TableSide.A
	_paddle_b_x = 0.0
	_paddle_b_z = paddle_z_max * Globals.TableSide.B
	_reset_serve()


func _reset_serve() -> void:
	_state = State.SERVE
	_last_hitter = Globals.TableSide.NONE
	_has_served_bounced = false
	_has_bounced = false
	_hit_count = 0
	_is_drop = false
	_consecutive_player_drops = 0
	ball.velocity = Vector3.ZERO

	if _server == Globals.local_side:
		_status_message = "Clic pour servir\nSouris pour bouger\nSmash : clic gauche\nAmorti : clic droit"
	else:
		_status_message = "L'autre sert..."
		_timer = ai_serve_timer


func _serve_state(delta: float) -> void:
	if _server == Globals.TableSide.A:
		ball.position = Vector3(_paddle_a_x, serve_ball_height, _paddle_a_z)
		if _is_click_just_pressed():
			_launch_serve(_paddle_a_x)
	elif _server == Globals.TableSide.B:
		ball.position = Vector3(_paddle_b_x, serve_ball_height, _paddle_b_z)
		_timer -= delta
		if _timer <= 0.0:
			_launch_serve(_paddle_b_x)


func _launch_serve(x: float) -> void:
	_status_message = ""
	ball.velocity = Vector3((randf_range(-0.5, 0.5) - x) / 0.95, 0.0, serve_speed * -_server)
	_last_hitter = _server
	_state = State.PLAY
	_animate_paddle_swing(_server, 40.0)
	_play_hit_sound(Shot.NORMAL)


func _is_click_just_pressed() -> bool:
	return Input.is_action_just_pressed("smash")


func _is_smash_requested() -> bool:
	return Input.is_action_pressed("smash")


func _is_drop_requested() -> bool:
	return Input.is_action_pressed("drop")


func _play_state(delta: float) -> void:
	ball.move(delta)

	# net
	if ball.hits_net():
		_play_net_sound()
		_end_point(-_last_hitter, "Filet !")
		return

	# bounced
	var bounced: Globals.TableSide = ball.bounce()
	if bounced != Globals.TableSide.NONE:
		_play_bounce_sound()
		if bounced == _last_hitter:
			if not _has_served_bounced:
				_has_served_bounced = true
			else:
				_end_point(-_last_hitter, "Faute !")
		elif _has_bounced:
			_end_point(_last_hitter, "Faute !")
		else:
			_has_bounced = true
			# TODO: pas ouf de mettre ce code ici
			if _is_drop:
				ball.velocity.z *= 0.45
				ball.velocity.y *= 0.85
				_is_drop = false

	# shot
	if (
		ball.velocity.z > 0.0
		and ball.previous_position.z < _previous_paddle_a_z
		and ball.position.z >= _paddle_a_z
	):
		_try_hit_ball(Globals.TableSide.A, _paddle_a_x)
	elif (
		ball.velocity.z < 0.0
		and ball.previous_position.z > _previous_paddle_b_z
		and ball.position.z <= _paddle_b_z
	):
		_try_hit_ball(Globals.TableSide.B, _paddle_b_x)

	# out
	if ball.is_out():
		if _has_bounced:
			_end_point(_last_hitter, "Dehors !")
		else:
			_end_point(-_last_hitter, "Dehors !")


func _choose_shot(table_side: int) -> Shot:
	if table_side == Globals.TableSide.A:
		if _is_smash_requested():
			return Shot.SMASH
		if _is_drop_requested():
			return Shot.DROP
	elif table_side == Globals.TableSide.B:
		var dice: float = randf()
		if ball.position.y > 0.25 and dice < 0.15:
			return Shot.SMASH
		if _hit_count >= 1 and dice > 0.85:
			return Shot.DROP

	return Shot.NORMAL


func _end_point(winner: Globals.TableSide, reason: String = "") -> void:
	if _state != State.PLAY:
		return

	if winner == Globals.TableSide.A:
		_player_a_score += 1
	elif winner == Globals.TableSide.B:
		_player_b_score += 1

	_state = State.POINT
	_timer = 2.0
	_play_score_sound()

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


func _update_player_paddle(delta: float) -> void:
	_previous_paddle_a_z = _paddle_a_z

	_paddle_a_target_x += _mouse_motion.x * Settings.mouse_sensitivity
	_paddle_a_target_z += _mouse_motion.y * Settings.mouse_sensitivity
	_mouse_motion = Vector2.ZERO

	if _state == State.SERVE and _server == Globals.TableSide.A:
		_paddle_a_target_z = paddle_z_max

	_paddle_a_target_x = clampf(_paddle_a_target_x, paddle_x_min, paddle_x_max)
	_paddle_a_target_z = clampf(_paddle_a_target_z, paddle_z_min, paddle_z_max)

	var weight: float = 1.0 - exp(-mouse_responsiveness * delta)
	var nx: float = lerpf(_paddle_a_x, _paddle_a_target_x, weight)
	var nz: float = lerpf(_paddle_a_z, _paddle_a_target_z, weight)

	_paddle_a_velocity_x = (nx - _paddle_a_x) / delta

	_paddle_a_x = nx
	_paddle_a_z = nz


func _update_ai_paddle(delta: float) -> void:
	_previous_paddle_b_z = _paddle_b_z

	var target_x: float = 0.0
	var target_z: float = -paddle_z_max

	if _state == State.PLAY and ball.velocity.z < 0.0 and _last_hitter == Globals.TableSide.A:
		# elle avance seulement pour intercepter la balle
		var interception: Vector2 = _predict_ai_interception()
		target_x = interception.x + _ai_positioning_error
		target_z = interception.y
	elif _state == State.SERVE and _server == Globals.TableSide.B:
		target_x = ball.position.x

	_paddle_b_target_x = clampf(target_x, paddle_x_min, paddle_x_max)
	_paddle_b_target_z = clampf(target_z, -paddle_z_max, -ai_paddle_z_min)

	var nx := move_toward(_paddle_b_x, _paddle_b_target_x, delta * ai_speed)
	var nz := move_toward(_paddle_b_z, _paddle_b_target_z, delta * ai_forward_speed)

	_paddle_b_velocity_x = (nx - _paddle_b_x) / delta

	_paddle_b_x = nx
	_paddle_b_z = nz


func _update_visuals(delta: float) -> void:
	paddle_a.position = Vector3(_paddle_a_x, paddle_y, _paddle_a_z)
	paddle_b.position = Vector3(_paddle_b_x, paddle_y, _paddle_b_z)

	paddle_a.rotation.z = lerpf(
		paddle_a.rotation.z, clampf(-_paddle_a_velocity_x * 0.12, -0.45, 0.45), delta * 12.0
	)
	paddle_b.rotation.z = lerpf(
		paddle_b.rotation.z, clampf(-_paddle_b_velocity_x * 0.12, -0.45, 0.45), delta * 12.0
	)

	camera_3d.position.x = lerpf(camera_3d.position.x, ball.position.x * 0.15, delta * 2.0)
	camera_3d.look_at(Vector3(0, 0.05, 0))

	camera_3d.h_offset = randf_range(-_camera_shake, _camera_shake)
	camera_3d.v_offset = randf_range(-_camera_shake, _camera_shake)
	_camera_shake = move_toward(_camera_shake, 0.0, delta * 0.2)


func _animate_paddle_swing(table_side: Globals.TableSide, swing_degrees: float) -> void:
	if table_side == Globals.TableSide.A:
		paddle_a.scale = Vector3.ONE * 1.2
		paddle_a.rotation.x = deg_to_rad(swing_degrees)
		var tween: Tween = create_tween().set_parallel(true)
		tween.tween_property(paddle_a, "scale", Vector3.ONE, 0.2)
		tween.tween_property(paddle_a, "rotation:x", 0.0, 0.2)
	elif table_side == Globals.TableSide.B:
		paddle_b.scale = Vector3.ONE * 1.2
		paddle_b.rotation.x = deg_to_rad(-swing_degrees)
		var tween: Tween = create_tween().set_parallel(true)
		tween.tween_property(paddle_b, "scale", Vector3.ONE, 0.2)
		tween.tween_property(paddle_b, "rotation:x", 0.0, 0.2)


func _play_hit_sound(shot: Shot) -> void:
	match shot:
		Shot.NORMAL:
			hit_player.pitch_scale = 1.0
			hit_player.volume_db = 0.0
		Shot.SMASH:
			hit_player.pitch_scale = 0.8
			hit_player.volume_db = 4.0
		Shot.DROP:
			hit_player.pitch_scale = 1.3
			hit_player.volume_db = -4.0
	hit_player.play()


func _play_bounce_sound() -> void:
	bounce_player.play()


func _play_net_sound() -> void:
	net_player.play()


func _play_score_sound() -> void:
	score_player.play()


func _on_play_local() -> void:
	_start_new_game()


func _on_player_name_updated(player_name: String) -> void:
	hud.set_player_name(player_name)


func _on_difficulty_updated(difficulty: Settings.Difficulty) -> void:
	_set_difficulty(difficulty)


func _try_hit_ball(table_side: Globals.TableSide, x: float) -> void:
	if not _has_bounced or _last_hitter == table_side:
		return

	var is_in_reach: bool = (
		absf(ball.position.x - x) <= PADDLE_HIT_HALF_WIDTH
		and ball.position.y >= PADDLE_HIT_MIN_HEIGHT
		and ball.position.y <= PADDLE_HIT_MAX_HEIGHT
	)

	if not is_in_reach:
		return

	var shot: Shot = _choose_shot(table_side)
	_hit_count += 1
	_last_hitter = table_side
	_has_bounced = false
	_is_drop = shot == Shot.DROP
	if table_side == Globals.TableSide.A and shot != Shot.DROP:
		_consecutive_player_drops = 0

	var paddle_velocity_x: float = (
		_paddle_a_velocity_x if table_side == Globals.TableSide.A else _paddle_b_velocity_x
	)
	var hit_offset_ratio: float = (ball.position.x - x) / PADDLE_HIT_HALF_WIDTH
	var hit_height: float = maxf(ball.position.y, 0.08)
	var ball_speed: float = 0.0
	var target_x: float = 0.0
	var target_depth: float = 0.0
	var net_clearance_margin: float = 0.1

	match shot:
		Shot.DROP:
			ball_speed = drop_speed
			target_depth = randf_range(0.22, 0.42)
			if table_side == Globals.TableSide.A:
				# depuis le fond ou en série, l'amorti est plus long (donc plus facile à rattraper)
				target_depth += (
					(_paddle_a_z - paddle_z_min) * drop_back_penalty
					+ _consecutive_player_drops * drop_streak_penalty
				)
				_consecutive_player_drops += 1
			target_x = clampf(ball.position.x + hit_offset_ratio * 0.3, -0.55, 0.55)
		Shot.SMASH:
			ball_speed = smash_speed + minf(_hit_count * 0.08, 0.8)
			target_depth = randf_range(0.9, 1.22)
			target_x = clampf(
				ball.position.x + hit_offset_ratio * 0.7 + paddle_velocity_x * 0.25, -0.7, 0.7
			)
			net_clearance_margin = 0.04
			# risque : un smash sur une balle basse finit souvent dans le filet ou trop long
			var is_smash_missed: bool = (
				(hit_height < 0.18 and randf() < smash_low_ball_miss_probability)
				or randf() < smash_miss_probability
			)
			if is_smash_missed:
				target_depth = Table.HALF_LENGTH + 0.4
		_:
			ball_speed = shot_speed + minf(_hit_count * 0.12, 2.2)
			target_depth = randf_range(0.45, 1.15)
			if table_side == Globals.TableSide.A:
				target_x = clampf(
					x + hit_offset_ratio * 0.5 + paddle_velocity_x * 0.15, -0.65, 0.65
				)
			else:
				target_x = randf_range(-0.6, 0.6)
				if randf() < ai_miss_probability:
					target_x = signf(target_x) * randf_range(0.85, 1.1)  # coup raté : dehors

	if table_side == Globals.TableSide.A:
		_ai_positioning_error = randf_range(-0.12, 0.12)

	# la balle est frappée à la hauteur et à la profondeur de la raquette
	var paddle_z: float = _paddle_a_z if table_side == Globals.TableSide.A else _paddle_b_z
	ball.position = Vector3(ball.position.x, hit_height, paddle_z)
	_aim_ball_at_target(table_side, target_x, target_depth, ball_speed, net_clearance_margin)

	var swing_degrees: float = 40.0
	if shot == Shot.DROP:
		swing_degrees = 15.0
	elif shot == Shot.SMASH:
		swing_degrees = 85.0
		_camera_shake = camera_shake_intensity
	_animate_paddle_swing(table_side, swing_degrees)
	_play_hit_sound(shot)

	if shot == Shot.SMASH:
		_flash_message = "Smash !"
	elif shot == Shot.DROP:
		_flash_message = "Amorti..."


## Calcule la vitesse de la balle pour qu'elle rebondisse en
## (target_x, profondeur voulue de l'autre côté) en passant au-dessus du filet.
## Si le filet n'est pas franchi, la cible est reculée par pas de 10 cm.
func _aim_ball_at_target(
	hitter_side: int,
	target_x: float,
	target_depth_from_net: float,
	ball_speed: float,
	net_clearance_margin: float
) -> void:
	var start_z := ball.position.z
	var start_height := ball.position.y
	var current_depth := target_depth_from_net
	var vertical_speed := 0.0
	var flight_time := 1.0
	for attempt in 8:
		flight_time = absf(-hitter_side * current_depth - start_z) / ball_speed
		vertical_speed = (
			(ball.RADIUS - start_height - 0.5 * ball.gravity * flight_time * flight_time)
			/ flight_time
		)
		var flight_time_to_net := absf(start_z) / ball_speed
		var height_at_net := (
			start_height
			+ vertical_speed * flight_time_to_net
			+ 0.5 * ball.gravity * flight_time_to_net * flight_time_to_net
		)
		if height_at_net > Table.NET_HEIGHT + net_clearance_margin:
			break
		current_depth = minf(current_depth + 0.1, maxf(current_depth, Table.HALF_LENGTH - 0.1))
	ball.velocity = Vector3(
		(target_x - ball.position.x) / flight_time, vertical_speed, -hitter_side * ball_speed
	)


func _predict_ai_interception() -> Vector2:
	var predicted_position: Vector3 = ball.position
	var predicted_velocity: Vector3 = ball.velocity
	var has_bounced: bool = _has_bounced
	var step: float = 1.0 / 60.0
	var best_interception: Vector2 = Vector2(predicted_position.x, -paddle_z_max)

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
				if _is_drop:
					predicted_velocity.z *= 0.45
					predicted_velocity.y *= 0.85

		var is_reachable: bool = (
			has_bounced
			and predicted_position.y >= 0.0
			and predicted_position.y <= 0.5
			and predicted_position.z < -0.25
		)
		if is_reachable:
			best_interception = Vector2(
				predicted_position.x, clampf(predicted_position.z, -paddle_z_max, -ai_paddle_z_min)
			)
			if predicted_position.z <= -1.3:
				return best_interception

		if predicted_position.z < -2.4 or predicted_position.y < -0.5:
			break
	return best_interception
