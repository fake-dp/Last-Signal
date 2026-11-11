extends Node
## 전역 시그널 허브. 시스템 간 통신은 여기를 거친다 (노드 경로 직접 참조 금지).

# --- 플레이어 ---
signal player_health_changed(current: float, maximum: float)
signal player_died

# --- 무기 ---
signal weapon_equipped(weapon_data: WeaponData)
signal weapon_ammo_changed(in_magazine: int, in_reserve: int)
signal weapon_reload_started(duration: float)
signal weapon_reload_finished
signal weapon_aim_changed(blend: float)

# --- 전투 ---
## 플레이어의 사격이 Hitbox에 명중했을 때. zone은 Hitbox.Zone 값.
signal hit_confirmed(zone: int, killed: bool)
## 탄이 표면에 맞았을 때 (착탄 이펙트용). surface는 표면 재질 태그.
signal bullet_impact(position: Vector3, normal: Vector3, surface: StringName)
## 총성 등 AI가 들을 수 있는 소리 (M2 감지에서 사용).
signal noise_emitted(position: Vector3, loudness: float)

# --- 사격장 / 스테이지 ---
signal target_destroyed(target: Node)
