class_name PlayerMovementData
extends Resource
## 플레이어 이동·카메라 수치. data/player/movement.tres

@export_group("속도 (m/s)")
@export var walk_speed: float = 0.0
@export var sprint_speed: float = 0.0
@export var crouch_speed: float = 0.0

@export_group("가속 (m/s²)")
@export var ground_acceleration: float = 0.0
@export var ground_deceleration: float = 0.0
@export var air_acceleration: float = 0.0

@export_group("점프 · 중력")
@export var jump_velocity: float = 0.0
@export var gravity_scale: float = 1.0

@export_group("몸 크기 (m)")
@export var capsule_radius: float = 0.0
@export var stand_height: float = 0.0
@export var crouch_height: float = 0.0
## 머리 꼭대기에서 눈까지 거리.
@export var eye_offset: float = 0.0
## 앉기/서기 전환 속도(m/s).
@export var crouch_transition_speed: float = 0.0

@export_group("슬라이딩")
## 슬라이딩을 시작할 수 있는 최소 속도.
@export var slide_min_entry_speed: float = 0.0
## 시작 시 이 속도까지 끌어올린다.
@export var slide_boost_speed: float = 0.0
## 감속(m/s²).
@export var slide_friction: float = 0.0
## 이 속도 아래로 떨어지면 끝난다.
@export var slide_end_speed: float = 0.0
@export var slide_max_duration: float = 0.0
@export var slide_cooldown: float = 0.0

@export_group("기울이기")
@export var lean_angle: float = 0.0
@export var lean_offset: float = 0.0
## 기울이기 전환 속도(1/초).
@export var lean_speed: float = 0.0
## 벽과 유지할 최소 간격(m).
@export var lean_wall_margin: float = 0.0

@export_group("시점")
## 위아래 시점 한계(도).
@export var pitch_limit: float = 0.0

@export_group("머리 흔들림")
## 이동 1m당 위상 진행(라디안).
@export var bob_frequency: float = 0.0
@export var bob_amplitude_vertical: float = 0.0
@export var bob_amplitude_horizontal: float = 0.0
## 흔들림이 켜지고 꺼지는 속도(1/초).
@export var bob_blend_speed: float = 0.0
## 이 속도 이상일 때만 흔들린다.
@export var bob_min_speed: float = 0.0

@export_group("착지 충격")
## 낙하 속도 1m/s당 카메라가 받는 아래쪽 속도.
@export var landing_impulse: float = 0.0
## 이 낙하 속도 미만은 무시한다.
@export var landing_min_fall_speed: float = 0.0
@export var landing_max_dip: float = 0.0
@export var landing_stiffness: float = 0.0
@export var landing_damping: float = 0.0

@export_group("발소리")
## 이만큼 걸을 때마다 발소리가 난다(m).
@export var footstep_distance: float = 0.0
## 이 속도보다 빨리 떨어져 착지하면 착지음이 난다(m/s).
@export var landing_sound_speed: float = 0.0
