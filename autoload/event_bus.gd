extends Node
## 전역 시그널 허브. 시스템 간 통신은 여기를 거친다 (노드 경로 직접 참조 금지).

# --- 플레이어 ---
signal player_health_changed(current: float, maximum: float)
signal player_died
## 방탄판 개수와 맨 바깥 판의 남은 비율(0~1).
signal player_armor_changed(plates: int, top_plate_ratio: float)
## 플레이어가 피해를 받았다 (피격 방향 표시용). info.direction 은 공격이 날아온 방향.
signal player_damaged(info: DamageInfo)
## 바라보는 상호작용 대상의 안내 문구. 없으면 빈 문자열.
signal interact_prompt_changed(prompt: String)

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

# --- 적 ---
signal enemy_died(enemy: Node, info: DamageInfo)

# --- 사격장 / 스테이지 ---
signal target_destroyed(target: Node)
## index 는 1부터.
signal wave_started(index: int, total: int)
signal wave_cleared(index: int, total: int)
signal waves_completed
## 이번 웨이브에서 아직 처치하지 못한 적 수(아직 나오지 않은 적 포함).
signal enemies_remaining_changed(remaining: int)
## 화면 중앙에 잠깐 띄우는 안내 문구.
signal announcement(text: String)
## 스테이지 결과. 성공/실패와 안내 문구.
signal stage_result(success: bool, text: String)
