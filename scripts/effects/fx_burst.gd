class_name FxBurst
extends Node3D
## 파티클 묶음 하나(폭발·먼지·증기 등). 자식 CPUParticles3D 를 한꺼번에 다룬다.
## 한 번 터지는 것은 play(), 계속 나오는 것은 set_flowing() 으로 켜고 끈다.


func _ready() -> void:
	for particles: CPUParticles3D in _particles():
		particles.emitting = false


## 지정한 자리에서 한 번 터뜨린다.
func play(at: Vector3) -> void:
	global_position = at
	for particles: CPUParticles3D in _particles():
		particles.restart()
		particles.emitting = true


## 계속 나오는 효과를 켜거나 끈다(불길·증기).
func set_flowing(on: bool) -> void:
	for particles: CPUParticles3D in _particles():
		if particles.emitting != on:
			particles.emitting = on


func is_flowing() -> bool:
	for particles: CPUParticles3D in _particles():
		if particles.emitting:
			return true
	return false


## 색을 입힌다(산성은 초록, 불은 주황처럼 같은 효과를 돌려쓴다).
func tint(color: Color) -> void:
	for particles: CPUParticles3D in _particles():
		particles.color = Color(color.r, color.g, color.b, particles.color.a)


## 나오는 범위(상자의 절반 크기)를 맞춘다.
func set_box(extents: Vector3) -> void:
	for particles: CPUParticles3D in _particles():
		particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		particles.emission_box_extents = extents


func _particles() -> Array[CPUParticles3D]:
	var list: Array[CPUParticles3D] = []
	for child: Node in get_children():
		if child is CPUParticles3D:
			list.append(child)
	return list
