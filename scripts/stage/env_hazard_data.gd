class_name EnvHazardData
extends Resource
## 맵에 고정된 환경 위험(증기 분출구·누전 바닥) 수치. data/stages/hazard_*.tres
## 대기 → 예고 → 분출을 되풀이한다.

@export var display_name: String = ""
## 꺼져 있는 시간, 예고 시간(피할 틈), 켜져 있는 시간(초).
@export var idle_time: float = 0.0
@export var warn_time: float = 0.0
@export var active_time: float = 0.0
## 켜져 있는 동안의 피해 간격(초)과 한 번의 피해.
@export var tick: float = 0.0
@export var damage: float = 0.0
@export var hurts_enemies: bool = true
## 켜질 때의 소리 id(SoundBank).
@export var sound: StringName = &""
## 켜져 있는 동안 나오는 파티클(FxBurst 씬).
@export var effect: PackedScene
@export_group("표시")
@export var idle_color: Color = Color(1, 1, 1, 0.0)
@export var warn_color: Color = Color(1, 1, 1, 0.2)
@export var active_color: Color = Color(1, 1, 1, 0.6)
