class_name AlphaData
extends BruteData
## 최종 실험체 "알파" 전용 수치. data/enemies/alpha.tres
## 브루트의 단계·돌진·광폭화에 산성 투사체가 더해진다.

@export_group("산성")
@export var spit: ThrowableData
@export var spit_from_phase: int = 0
@export var spit_min_range: float = 0.0
@export var spit_max_range: float = 0.0
## 뱉기 전 종양이 부푸는 시간(초) — 위협 신호.
@export var spit_windup: float = 0.0
@export var spit_cooldown: float = 0.0
@export var spit_swell_scale: float = 1.0
