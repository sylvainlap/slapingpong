class_name Paddle
extends Node3D

const HIT_HALF_WIDTH: float = 0.30 / 2
const HIT_MIN_HEIGHT: float = -0.1
const HIT_MAX_HEIGHT: float = 0.5

@export var x_min: float = -1.0
@export var x_max: float = 1.0
@export var y: float = 0.2
@export var depth_min: float = 0.3
@export var depth_max: float = 1.7
@export var speed: float = 4.0
@export var responsiveness: float = 30.0
@export var table_side: Globals.TableSide = Globals.TableSide.NONE

var previous_position: Vector3 = Vector3.ZERO
var velocity: Vector3 = Vector3.ZERO

@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var hit_audio_stream_player_3d: AudioStreamPlayer3D = $HitAudioStreamPlayer3D


func move(target_position: Vector3, delta: float) -> void:
	previous_position = position

	var weight: float = 1.0 - exp(-responsiveness * delta)
	var smoothed: Vector3 = position.lerp(clamp_to_zone(target_position), weight)
	var step: Vector3 = (smoothed - position).limit_length(speed * delta)

	position += step
	velocity = (position - previous_position) / delta

	# TODO: pas sûr que le manche aille dans la bonne direction
	rotation.z = lerpf(rotation.z, clampf(-velocity.x * 0.12, -0.45, 0.45), delta * 12.0)


func swing(shot: Globals.Shot) -> void:
	if shot == Globals.Shot.NORMAL:
		animation_player.play("normal")
		hit_audio_stream_player_3d.pitch_scale = 1.0
		hit_audio_stream_player_3d.volume_db = 0.0
	elif shot == Globals.Shot.SMASH:
		animation_player.play("smash")
		hit_audio_stream_player_3d.pitch_scale = 0.8
		hit_audio_stream_player_3d.volume_db = 4.0
	elif shot == Globals.Shot.DROP:
		animation_player.play("drop")
		hit_audio_stream_player_3d.pitch_scale = 1.2
		hit_audio_stream_player_3d.volume_db = -4.0

	hit_audio_stream_player_3d.play()


func clamp_to_zone(target_position: Vector3) -> Vector3:
	var x: float = clampf(target_position.x, x_min, x_max)
	var depth: float = clampf(target_position.z * table_side, depth_min, depth_max)
	return Vector3(x, y, depth * table_side)


func is_in_reach(ball_position: Vector3) -> bool:
	return (
		absf(ball_position.x - position.x) <= HIT_HALF_WIDTH
		and ball_position.y >= HIT_MIN_HEIGHT
		and ball_position.y <= HIT_MAX_HEIGHT
	)
