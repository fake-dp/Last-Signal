class_name PhysicsLayers
extends RefCounted
## 3D 물리 레이어 비트 (project.godot 의 layer_names 와 같은 순서).

const WORLD: int = 1 << 0
const PLAYER: int = 1 << 1
const ENEMY: int = 1 << 2
const HITBOX: int = 1 << 3
const INTERACTABLE: int = 1 << 4
## 국면 진행을 막는 문. 내비메시 베이크에는 포함하지 않는다.
const GATE: int = 1 << 5

## 총알(히트스캔)이 맞는 대상.
const BULLET_MASK: int = WORLD | HITBOX | GATE
