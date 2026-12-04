class_name Ball
extends Node3D

const RADIUS: float = 0.03

@export var gravity: float = -7.0
@export var bounce_restitution: float = 0.85
@export var bounce_damping: float = 0.98
@export var out_of_play_x: float = 2.0
@export var out_of_play_y: float = -0.1
@export var out_of_play_z: float = 1.8
@export var base_speed: float = 3.0
@export var min_speed: float = 1.5
@export var max_speed: float = 8.0
@export var normal_speed_multiplier: float = 1.1
@export var smash_speed_multiplier: float = 2.4
@export var drop_speed_multiplier: float = 0.65

var previous_position: Vector3 = Vector3.ZERO
var velocity: Vector3 = Vector3.ZERO
var speed: float = 0.0
var last_hitter_side: Globals.TableSide = Globals.TableSide.NONE
var last_bounce_side: Globals.TableSide = Globals.TableSide.NONE
var bounce_count: int = 0
var hit_count: int = 0

@onready var ball_mesh: MeshInstance3D = $BallMesh
@onready var bounce_audio_stream_player_3d: AudioStreamPlayer3D = $BounceAudioStreamPlayer3D
@onready var net_audio_stream_player_3d: AudioStreamPlayer3D = $NetAudioStreamPlayer3D
@onready var explosion_particles_3d: GPUParticles3D = $ExplosionParticles3D


func respawn() -> void:
	ball_mesh.show()
	velocity = Vector3.ZERO
	speed = base_speed
	last_hitter_side = Globals.TableSide.NONE
	hit_count = 0


func reset_bounce() -> void:
	last_bounce_side = Globals.TableSide.NONE
	bounce_count = 0


func apply_difficulty(difficulty: Globals.Difficulty) -> void:
	match difficulty:
		Globals.Difficulty.EASY:
			base_speed = 2.0
		Globals.Difficulty.NORMAL:
			base_speed = 3.0
		Globals.Difficulty.DIFFICULT:
			base_speed = 4.0


func move(delta: float) -> void:
	previous_position = position
	velocity.y += gravity * delta
	position += velocity * delta


func bounce() -> Globals.TableSide:
	if not is_landing_on_table(position, velocity):
		return Globals.TableSide.NONE

	position.y = RADIUS
	velocity.y = -velocity.y * bounce_restitution
	velocity.x *= bounce_damping
	velocity.z *= bounce_damping

	bounce_audio_stream_player_3d.play()

	var side: Globals.TableSide

	if position.z > 0.0:
		side = Globals.TableSide.A
	elif position.z < 0.0:
		side = Globals.TableSide.B

	if side == last_bounce_side:
		bounce_count += 1
	else:
		last_bounce_side = side
		bounce_count = 1

	return side


func is_landing_on_table(position_in: Vector3, velocity_in: Vector3) -> bool:
	return (
		velocity_in.y < 0.0
		and position_in.y <= RADIUS
		and absf(position_in.x) <= Table.HALF_WIDTH
		and absf(position_in.z) <= Table.HALF_LENGTH
	)


func is_out() -> bool:
	return (
		absf(position.x) > out_of_play_x
		or position.y < out_of_play_y
		or absf(position.z) > out_of_play_z
	)


func hits_net() -> bool:
	if previous_position.z * position.z < 0.0:
		var crossing_fraction: float = previous_position.z / (previous_position.z - position.z)
		var at_net: Vector3 = previous_position.lerp(position, crossing_fraction)
		if at_net.y < Table.NET_HEIGHT + RADIUS * 0.5 and absf(at_net.x) < Table.HALF_NET_WIDTH:
			net_audio_stream_player_3d.play()
			return true

	return false


func apply_speed_multiplier(shot: Globals.Shot) -> void:
	if shot == Globals.Shot.NORMAL:
		speed *= normal_speed_multiplier
	if shot == Globals.Shot.SMASH:
		speed *= smash_speed_multiplier
	if shot == Globals.Shot.DROP:
		speed *= drop_speed_multiplier

	speed = clampf(speed, min_speed, max_speed)
	print("shot: " + str(shot))
	print("speed: " + str(speed))


func aim_over_net(target: Vector3) -> void:
	var to_net: float = absf(position.z)
	var after_net: float = absf(target.z)

	var y_at_net: float = lerpf(position.y, RADIUS, to_net / (to_net + after_net))
	var y_with_margin: float = Table.NET_HEIGHT + RADIUS * 0.5 + 0.05

	if y_at_net < y_with_margin:
		# chute libre : y(t) = y0 + vy.t + 1/2.g.t²
		# vy est imposée par le rebond : y(T) = RADIUS, avec T = (to_net + after_net) / speed
		# en remplaçant vy, au filet (t = to_net / speed, T - t = after_net / speed) on trouve :
		# y_filet = y_at_net + 1/2.|g|.t.(T - t) = y_at_net + 1/2.|g|.to_net.after_net / speed²
		# on veut y_filet > y_with_margin
		# donc 1/2.|g|.to_net.after_net / speed² > y_with_margin - y_at_net
		# donc speed < sqrt(1/2.|g|.to_net.after_net / (y_with_margin - y_at_net))
		# on ne baisse la vitesse que si elle est trop grande pour passer
		speed = minf(speed, sqrt(-0.5 * gravity * to_net * after_net / (y_with_margin - y_at_net)))

	_launch_towards(Vector3(target.x, RADIUS, target.z))


func aim_into_net(target: Vector3) -> void:
	var to_net: float = absf(position.z)
	var after_net: float = absf(target.z)

	var x_at_net: float = lerpf(position.x, target.x, to_net / (to_net + after_net))

	_launch_towards(Vector3(x_at_net, Table.NET_HEIGHT * 0.5, 0.0))


func explode() -> void:
	velocity = Vector3.ZERO
	ball_mesh.hide()
	explosion_particles_3d.restart()


func _launch_towards(target: Vector3) -> void:
	var flight_time: float = absf(target.z - position.z) / speed

	# chute libre : y(t) = y0 + v.t + 1/2.g.t²
	# on veut y(t) = target.y donc v = (target.y - y0 - 1/2.g.t²) / t
	var vertical_speed: float = (
		(target.y - position.y - 0.5 * gravity * pow(flight_time, 2)) / flight_time
	)

	velocity = Vector3(
		(target.x - position.x) / flight_time, vertical_speed, signf(target.z - position.z) * speed
	)
