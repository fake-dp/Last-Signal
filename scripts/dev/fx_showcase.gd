extends Node3D
## 개발용: 이펙트를 한 화면에서 되풀이해 본다(폭발 · 불길 · 가스 · 증기 · 누전 · 착탄 · 예광 · 탄피).
## 에디터에서 이 씬을 열고 ⌘R. 게임에는 쓰이지 않는다.

const ONE_SHOT: Array[String] = ["explosion", "impact_dust", "impact_blood"]
const FLOWING: Array[String] = ["flames", "gas", "steam", "sparks"]
## 한 번 터지는 효과를 다시 터뜨리는 간격(초).
@export var interval: float = 2.0

var _bursts: Array[FxBurst] = []
var _timer: float = 0.0
var _pool: EffectsPool


func _ready() -> void:
	var x: float = -6.0
	for name: String in ONE_SHOT + FLOWING:
		var fx: FxBurst = (load("res://scenes/effects/%s.tscn" % name) as PackedScene).instantiate()
		add_child(fx)
		fx.position = Vector3(x, 0.1, 0.0)
		if FLOWING.has(name):
			fx.set_flowing(true)
		else:
			_bursts.append(fx)
		x += 2.0
	_pool = EffectsPool.new()
	_pool.data = load("res://data/effects/effects.tres")
	add_child(_pool)


func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = interval
	for fx: FxBurst in _bursts:
		fx.play(fx.global_position)
	for i: int in 4:
		_pool.show_tracer(Vector3(-7.0, 2.4 + i * 0.25, 2.0), Vector3(7.0, 2.6 + i * 0.25, -3.0))
		_pool.eject_casing(Transform3D(Basis.IDENTITY, Vector3(-1.0 + i * 0.6, 2.0, 1.5)), Vector3(1.0, 1.0, 0.0))
