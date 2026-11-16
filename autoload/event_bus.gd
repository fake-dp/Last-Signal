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
## 플레이어가 한 발 쐈다 (명중률 집계용).
signal weapon_fired
signal weapon_equipped(weapon_data: WeaponData)
signal weapon_ammo_changed(in_magazine: int, in_reserve: int)
signal weapon_reload_started(duration: float)
signal weapon_reload_finished
signal weapon_aim_changed(blend: float)

## 투척물 개수가 바뀌었다 (HUD).
signal throwables_changed(primary_name: String, primary_count: int, secondary_name: String, secondary_count: int)

# --- 전투 ---
## 플레이어의 사격이 Hitbox에 명중했을 때. zone은 Hitbox.Zone 값.
signal hit_confirmed(zone: int, killed: bool)
## 탄이 표면에 맞았을 때 (착탄 이펙트용). surface는 표면 재질 태그.
signal bullet_impact(position: Vector3, normal: Vector3, surface: StringName)
## 탄피가 튀어나온다(EffectsPool). at 은 배출구의 위치·방향, direction 은 날아가는 방향.
signal casing_ejected(at: Transform3D, direction: Vector3)
## 총알이 지나간 자리(예광). 총구에서 착탄점까지.
signal tracer_fired(from: Vector3, to: Vector3)
## 총성 등 AI가 들을 수 있는 소리 (M2 감지에서 사용).
signal noise_emitted(position: Vector3, loudness: float)

# --- 적 ---
signal enemy_died(enemy: Node, info: DamageInfo)
## 쓰러졌던 적이 되살아났다(위생병).
signal enemy_revived(enemy: Node)
## 대기 중이던 적이 플레이어를 발견했다 (잠입 국면).
signal enemy_alerted(enemy: Node)

## 바닥에 위험 구역(독가스 등)을 남긴다. HazardPool 이 처리한다.
signal hazard_requested(data: HazardData, position: Vector3)
## 적(스크리머·보스)이 증원을 부른다. WaveDirector 가 생성한다.
signal reinforcements_requested(source: Node3D, enemy_scene: PackedScene, count: int)
## 보스 체력·단계. 보스가 죽으면 boss_defeated.
signal boss_health_changed(boss_name: String, current: float, maximum: float)
signal boss_phase_changed(phase: int)
signal boss_defeated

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

# --- 스테이지 진행 (StageController) ---
## index 는 1부터.
signal phase_started(index: int, total: int, phase: PhaseData)
signal phase_completed(index: int, total: int, phase: PhaseData)
## HUD 상단 목표 문구와 진행 상황(예: "웨이브 2 / 4 · 남은 적 7").
signal objective_changed(title: String, detail: String)
## 목표 위치 표시. active 가 false 면 숨긴다.
signal objective_marker_changed(active: bool, position: Vector3)
signal search_item_collected(item: Node)
## 맵에서 부품 상자를 주웠다.
signal parts_collected(amount: int)
## 수집품(문서·녹음)을 주웠다.
signal collectible_found(collectible: CollectibleData)
signal checkpoint_restored(phase_index: int)
signal stage_completed(stats: StageStats)
## 사망·호위 실패 등. reason 은 표시용 문구.
signal stage_failed(reason: String)

# --- 무전 ---
## 자막이 바뀌었다. text 가 비면 자막을 지운다.
signal radio_line_changed(speaker: String, text: String)
