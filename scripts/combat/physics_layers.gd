class_name PhysicsLayers
extends RefCounted
## 3D 물리 레이어 비트 (project.godot 의 layer_names 와 같은 순서).

const WORLD: int = 1 << 0
const PLAYER: int = 1 << 1
const ENEMY: int = 1 << 2
const HITBOX: int = 1 << 3
const INTERACTABLE: int = 1 << 4

## 총알(히트스캔)이 맞는 대상.
const BULLET_MASK: int = WORLD | HITBOX
