class_name Ball
extends Node3D

const RADIUS: float = 0.03

@export var gravity: float = -7.0
@export var bounce_restitution: float = 0.85
@export var bounce_damping: float = 0.98
@export var out_of_play_x: float = 3.0
@export var out_of_play_y: float = -0.7
@export var out_of_play_z: float = 2.6

var previous_position: Vector3 = Vector3.ZERO
var velocity: Vector3 = Vector3.ZERO

@onready var bounce_audio_stream_player_3d: AudioStreamPlayer3D = $BounceAudioStreamPlayer3D
@onready var net_audio_stream_player_3d: AudioStreamPlayer3D = $NetAudioStreamPlayer3D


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

	if position.z > 0.0:
		return Globals.TableSide.A

	return Globals.TableSide.B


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
		if at_net.y < Table.NET_HEIGHT + RADIUS / 2.0 and absf(at_net.x) < Table.HALF_NET_WIDTH:
			net_audio_stream_player_3d.play()
			return true

	return false
