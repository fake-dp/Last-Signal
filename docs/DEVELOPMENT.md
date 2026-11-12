# Last Signal — 개발 문서 (v0.1)

엔진·구조·시스템 설계·성능·에셋 관리·마일스톤·빌드/배포.
기획: [PLANNING.md](PLANNING.md) · 디자인: [DESIGN.md](DESIGN.md)

---

## 1. 기술 스택

| 영역 | 선택 | 비고 |
|---|---|---|
| 엔진 | **Godot 4.7.2 stable** | 무료·오픈소스. 버전은 `project.godot`과 `tools/GODOT_VERSION`에 고정 |
| 언어 | **GDScript (정적 타입)** | 모든 변수·함수에 타입 표기. C#은 쓰지 않음 |
| 렌더러 | Forward+ | Windows: Vulkan/D3D12, macOS: Metal |
| 물리 | Jolt Physics + 물리 보간 | 60Hz 물리, 카메라는 렌더 프레임마다 직접 갱신 |
| 테스트 | **GUT 9.7.1** (`addons/gut`, M0에서 확정) | 헤드리스 실행: `tools/run_tests.sh` |
| 버전 관리 | Git + Git LFS (중간 크기 에셋) | §6 참고 |
| 빌드 | Godot export (Windows x86_64, macOS Universal) | GitHub Actions로 자동화 |
| 배포 | itch.io (무료) | macOS 서명·공증은 하지 않음(처음 실행 안내로 대체) |

---

## 2. 폴더 구조

```
project.godot
default_bus_layout.tres   # 오디오 버스: Gunfire/Enemies/Ambient/Music/Radio/UI
addons/gut/               # 테스트 프레임워크 (GUT, MIT)
autoload/                 # 전역 싱글톤
  game_state.gd           # 진행도, 현재 장/스테이지, 난이도
  save_manager.gd         # user:// 저장/불러오기 (JSON)
  event_bus.gd            # 전역 시그널
  audio_manager.gd        # 버스·풀링된 3D 사운드
  radio.gd                # 무전 자막 큐
  player_profile.gd       # 영구 진행: 크레딧·부품, 보유 무기·강화, 장비, 특성, 클리어 기록
  graphics.gd             # 그래픽 옵션(프리셋·개별)을 렌더러와 스테이지 환경에 적용
  settings.gd             # 그래픽/입력/오디오 설정
scenes/
  player/                 # 플레이어, 1인칭 카메라, 뷰모델
  weapons/                # 무기 씬
  enemies/{infected,soldiers,creatures,bosses}/
  stages/ch1_1/ ...       # 스테이지별 씬 (common/ = 보급 상자 등 공용, greybox_defense/, shooting_range/)
  ui/                     # 메뉴, HUD, 브리핑, 결과, 상점
scripts/
  player/ weapons/ combat/ ai/ stage/ ui/ util/   # combat = 피해 흐름(Hitbox·HealthComponent·DamageInfo)
  economy/                # 상점 목록·강화 규칙·특성·투척물 데이터 클래스
  graphics/               # 그래픽 프리셋, 스테이지 환경 등록, 깜빡이는 조명
shaders/                  # 후처리(비네트·필름 그레인)
data/                     # Resource(.tres) — 수치는 전부 여기
  weapons/*.tres          # WeaponData
  enemies/*.tres          # EnemyData
  stages/*.tres           # StageData (국면·웨이브 정의)
  difficulty/*.tres
  player/*.tres           # PlayerMovementData, PlayerStatsData
  targets/ effects/       # 사격장 표적, 착탄 자국 풀
  economy/catalog.tres    # ArmoryCatalog: 무기·특성·투척물·스테이지 목록과 시작 상태
  perks/ throwables/      # PerkData, ThrowableData
  graphics/               # 프리셋 4종, 스테이지 환경(env_*.tres), 조명 깜빡임 수치
assets/                   # 게임에 들어가는 최적화된 에셋 (LFS)
  textures/ models/ characters/ weapons/ audio/ fonts/
  hdri/                   # 하늘 (Poly Haven, 2K .hdr)
  materials/              # 표면 이름별 재질(ground/wall/block/prop/marker) — fetch_assets.py 가 생성
assets_src/               # 원본·고해상도 (gitignore, 다운로드 스크립트로 받음)
tools/
  setup_godot.sh          # 리눅스/맥에 Godot 바이너리(+ `--with-templates`로 export 템플릿) 설치
  run_tests.sh            # 헤드리스 임포트 검사 + GUT 테스트
  screenshot.sh / .gd     # 씬을 렌더링해 artifacts/ 에 PNG 저장
  greybox/                # 그레이박스 맵 생성 스크립트 (gen_*.gd + greybox_builder.gd)
  fetch_assets.py         # assets_manifest.json 기준으로 CC0 에셋 다운로드
  assets_manifest.json    # 에셋 목록: URL·라이선스·해상도·저장 경로
tests/
  unit/                   # 씬 없이 도는 로직 테스트
  integration/            # 씬을 띄워 입력을 넣어보는 통합·스모크 테스트
docs/
ASSETS_LICENSE.md
```

---

## 3. 핵심 시스템 설계

### 3.1 데이터 주도 원칙
- **게임 수치(데미지, 연사, 반동, 적 체력, 웨이브 구성, 가격)는 `data/`의 Resource에만** 둔다. 스크립트에 숫자를 흩뿌리지 않는다.
- 새 무기·적·스테이지는 Resource 추가 + 씬 배치만으로 만들 수 있어야 한다.

### 3.2 플레이어 (`CharacterBody3D`)
- 이동: 걷기/질주/앉기/슬라이딩/점프/기울이기. 가속·감속 곡선으로 묵직하게.
- 카메라: 머리 흔들림(bob), 착지 충격, 피격 흔들림 — 설정에서 끌 수 있음.
- 체력: 체력 100 + 방탄판(최대 3장). 보통 난이도에서 피격 5초 후 체력 일부 자동회복.
- 상호작용: 레이캐스트 + `Interactable` 인터페이스(문, 보급 상자, 목표물).

### 3.3 무기
- `WeaponData`: 데미지, 부위 배수, 연사 속도, 탄창, 재장전 시간(일반/빈 탄창), 반동 패턴(Vector2 배열), 탄 퍼짐(지향/조준), 사거리 감쇠, 조준 시간, 소리.
- 판정: 일반 총기는 **히트스캔(레이캐스트)**, 유탄·투척물은 물리 투사체.
- 관통: 얇은 재질(나무·석고)은 데미지 감소 후 관통 (선택, M7 이후).
- 반동: 패턴 + 랜덤 소량, 카메라 킥 + 뷰모델 킥 분리, 연사 중단 시 복귀.
- 뷰모델: 별도 렌더 레이어 + FOV 고정(벽 뚫림 방지). 재장전·교체·흔들림은 **절차 애니메이션(Tween/스프링)** 으로 시작.
  - M1 그레이박스는 카메라 자식 메시로 단순 구현(벽 뚫림·FOV 왜곡 있음). 레이어 분리·FOV 고정은 실제 모델이 들어오는 M5에서 적용.
- 무기 추가 = `WeaponData`(.tres) + 모형 씬 + `data/economy/catalog.tres`에 등록. 산탄(`pellets`), 한 발씩 장전(`reload_per_round`), 단발/자동, 칸(주/보조), 가격·해금 스테이지까지 데이터로 정한다.
- 플레이어는 `PlayerWeaponHandler`가 프로필의 장비(주무기·보조무기)를 씬으로 만들어 들고, 교체는 집어넣기 → 꺼내기 시간을 거친다. 강화·특성은 `PlayerProfile.build_weapon_data()`가 사본에 반영한다(원본 .tres는 바뀌지 않음).
- 투척물: `ThrowableData` + `ThrowableProjectile`(RigidBody, 풀링). 신관 또는 충돌 시 폭발, 벽 뒤는 피해 없음, 던진 사람도 다친다. 불길은 일정 간격으로 범위 피해.
- 투사체 무기(유탄 발사기): `WeaponData.projectile`에 `ThrowableData`를 넣으면 히트스캔 대신 그 투사체를 쏜다. 던져진 물체는 쏜 사람 아래에 두고 돌려쓴다.
- 로직(`Weapon`)과 모형(`WeaponViewmodel`)을 분리한다. `Weapon`은 씬 트리 없이 `tick()`만으로 돌아 테스트·적 AI에서 재사용한다.
- 착탄: 표면 재질 태그 → 데칼·파티클·소리 선택. 데칼은 풀링(최대 개수 제한).
- 이펙트(다듬기 ②): `EffectsPool`(StageKit)이 `EventBus.casing_ejected` / `tracer_fired` / `bullet_impact`를 듣고 탄피 · 예광 · 착탄 파편을 풀에서 꺼내 쓴다(수치는 `data/effects/effects.tres`). 뷰모델이 `Weapon.fired` / `shot_traced`를 받아 총구(`Muzzle`)와 배출구(`Eject`) 위치로 이벤트를 낸다. 파티클 묶음은 `FxBurst` 씬(`scenes/effects/`) — 한 번 터지는 것은 `play()`, 계속 나오는 것은 `set_flowing()`. 폭발 · 불길은 `ThrowableProjectile`, 가스는 `AreaHazard`, 증기 · 누전은 `EnvHazardData.effect`.
- 총기 모형(임시): `tools/greybox/gen_weapon_scenes.py`가 조각(상자 · 원통)과 양팔을 배치한 씬을 만든다.

### 3.4 피격 · 데미지
- `Hitbox`(Area3D 또는 본 부착 콜리전) + `HitboxType`(HEAD/BODY/LIMB).
- 데미지 흐름: 무기 → Hitbox → `HealthComponent.apply_damage(info)` → 반응(휘청·사망·래그돌).
- 사망: 래그돌 또는 사망 애니메이션 → 일정 시간 후 페이드·풀 반환.

### 3.5 적 AI
- 공통: **상태 기계**(Idle → Alert → Chase → Attack → Stagger → Dead), `NavigationAgent3D`로 길 찾기.
  - 구현(`scripts/ai/enemy.gd`): Idle / Chase / Attack / Stagger / Dead. Idle 은 잠입 국면의 보초용(M3) — 시야(거리·각도·가림, 앉으면 거리 감소)로 경계가 차오르고, 총성·피격에는 즉시 반응한다. 병사용 Alert(수색)·분대 전파는 M7.
  - 적은 `EnemyPool`이 씬별로 풀링한다(`activate` / `deactivate`). 새 적 = `EnemyData`(.tres) + 모형 씬.
  - 내비메시는 맵 씬의 `NavigationRegion3D`에 베이크해서 저장한다(정적 충돌체 기준).
  - 종별 특성은 스크립트를 나누지 않고 `EnemyData`의 값으로 켠다: 자폭(`explodes`, 블로터) · 죽을 때 폭발 · 독가스(`HazardData`) · 비명으로 증원 호출(`scream_*`, 스크리머) · 거리 유지 · 공격 시 돌진(`attack_lunge_speed`, 크롤러). 방어구·약점은 `Hitbox.damage_multiplier`(아머드의 몸통 0.2, 보스의 종양 1.5).
  - 증원은 `EventBus.reinforcements_requested` → `WaveDirector`가 생성하고, 웨이브 진행 중이면 그 웨이브의 적으로 센다.
- 감염자: 단순 추적 + 무리. 많은 수를 처리하도록 가볍게 (먼 개체는 AI·애니메이션 갱신 주기 낮춤).
- 병사: **엄폐 지점(`CoverPoint` 마커)** 선택 → 사격/재장전/측면 이동/수류탄. 분대 단위 역할 분담(제압·측면).
  - 구현(`scripts/ai/soldier.gd`, `Enemy` 상속 + `SoldierData`): `_process_chase`를 덮어써 전술 상태(MOVE / HIDE / AIM / FIRE / RELOAD / REVIVE)를 돈다. 역할(`SoldierData.Role`: 소총·돌격·저격·방패·유탄·위생·드론·중화기)에 따라 쓰는 값이 달라진다.
  - `CoverPoint`(`scripts/ai/cover_point.gd`, 그룹 `cover_points`)는 맵 생성기가 엄폐물 양쪽에 놓는다. 병사는 "목표에게서 가려짐 + 교전 거리 안 + 비어 있음(`claimed_by`)"인 자리를 고르고, 일부(`flank_ratio`)는 측면 자리를 고른다.
  - 사격은 히트스캔(퍼짐 + 목표 이동 속도에 따른 추가 퍼짐). 저격수는 조준 시작 위치에서 `dodge_distance` 이상 벗어나면 빗나간다.
  - 분대 경계는 `EventBus.enemy_alerted` → `alert_radius` 안의 병사. 위생병의 되살리기는 `Enemy.revive()` → `EventBus.enemy_revived` → `WaveDirector`가 생존 목록에 다시 넣는다.
  - 드론(`scripts/ai/drone.gd`)은 `Soldier`를 상속해 내비메시 없이 `hover_height`에서 선회한다.
  - 제압 사격·수색 상태는 아직 없다.
- 생명체: 종별 특수 이동(벽 타기, 은신, 땅 파기)은 개별 스크립트.
  - 구현(`scripts/ai/creatures/`, 수치는 `CreatureData`): 종마다 `Enemy`를 상속한 작은 스크립트.
    - `Hound` — `_chase_destination()` 훅을 덮어써 멀리서는 목표 둘레의 한 점(개체마다 다른 각도)으로 간다.
    - `Stalker` — 재질 투명도로 은신(근접·피격·손전등 빛에서 드러남) + 도약(`_try_ability` / `_process_ability`).
    - `Spitter` — `keep_distance`로 거리를 두고, `ProjectileLauncher`로 산성(`ThrowableData`)을 포물선으로 던진다.
    - `Breacher` — 돌진 + 벽 기절. 나타날 때 근처에 `BreachWall`(그룹 `breach_walls`, 내비메시에 굽지 않는 약한 벽)이 있으면 뚫고 나온다.
    - `Hive` — 이동 처리를 하지 않는다. `reinforce_at_self`로 `WaveDirector`가 증원을 제 옆에 내놓게 한다.
  - `ProjectileLauncher`(`scripts/ai/projectile_launcher.gd`): 적이 쓰는 투사체 풀. 물리 엔진의 기본 감쇠를 보정해 목표 지점에 떨어지게 던진다.
  - 플레이어 스크립트(`PlayerFlashlight` 등)를 적 스크립트에서 타입으로 참조하지 않는다 — 카탈로그 → 스테이지 → 적 씬 → 플레이어 → 카탈로그로 순환 참조가 생긴다. `target.get(&"flashlight")`처럼 값으로 읽는다.
- 모형(임시): 적 씬은 이름 붙은 상자 조각(Head · Torso · Arm* · Leg* · Armor* · Tumor*) + 같은 이름의 Hitbox 로 돼 있다. `Enemy._ready`에서 `BodyModel.dress`가 조각을 둥근 메시로 바꾸고 손·발·눈·헬멧을 붙이며, `BodyAnimator`가 매 틱 팔다리를 관절 기준으로 돌린다. 판정은 자세(든 팔 · 공격)만 따라간다 — 걸음마다 옮기면 물리 비용이 두 배다. `EnemyData.dress_model = false`면 건너뛴다(실제 모델용).
- 감지: 시야각 + 거리 + 소리(총성 이벤트) 기반. 잠입 국면에서 경계 게이지.
- 보스: 단계(Phase)별 상태 기계 + 약점 Hitbox.
  - 브루트(`scripts/ai/brute.gd`, `Enemy` 상속 + `BruteData`): 체력 비율로 단계가 오른다. 0단계 휘두른 뒤 빈틈 → 1단계 돌진(벽·기둥에 부딪히면 기절) → 2단계 광폭화(속도 증가, 증원 호출). `Enemy`의 `_try_ability` / `_process_ability` / `_after_attack` / `_move_speed` 훅을 덮어쓴다.
  - 카스텔(`scripts/ai/castel.gd`, `Soldier` 상속 + `CastelData`): 단계별로 머리·몸통 중심 `Hitbox` 배율이 바뀌고(`head_multiplier_by_phase`, `core_multiplier_by_phase`) 장갑 모형이 떨어진다. 드론·분대 호출은 `EventBus.reinforcements_requested`.
  - 알파(`scripts/ai/alpha.gd`, `Brute` 상속 + `AlphaData`): 브루트의 단계·돌진·광폭화에 산성 투사체. 죽으면 `boss_defeated` 대신 그룹 `final_target`의 `expose()`를 부른다.
  - 크로우(`scripts/ai/crow.gd`, `Soldier` 상속): `HealthComponent.invulnerable` + 피해 0의 `ArmorShield` 판정으로 보호되다가 `expose()` 뒤 병사처럼 싸운다. 죽으면 `boss_defeated`.
  - 보스전 국면은 `PhaseData.Kind.BOSS`(`PhaseBoss`): 맵의 `SentryPoint` 자리에 보스를 내놓고(여럿이면 첫 번째가 보스) `EventBus.boss_defeated`가 오면 완료. HUD 보스 체력 막대는 `EventBus.boss_health_changed`.

### 3.6 스테이지 · 국면 · 웨이브
- `StageData`: 국면 목록. 각 국면 = 종류(HOLD/SEARCH/PUSH/ESCORT/STEALTH/EXTRACT) + 목표 + 웨이브 목록 + 체크포인트 위치.
  - M3 구현: `StageData`(번호·제목·브리핑·국면들) → `PhaseData`(종류·목표 문구·휴식 시간·`WaveSetData`·종류별 설정·무전 대사).
  - 맵 쪽은 `Phases/<국면 id>` 노드(`PhaseAnchor`) 아래에 그 국면의 것들을 둔다: `Checkpoint`, `SpawnPoint`, `PhaseGate`(국면 시작 시 열리는 문), `GoalZone`, `SearchItem`, `SupplyCrate`, `EscortUnit` + `Path3D`, `SentryPoint`.
  - `StageController`(맵 루트)가 브리핑 → 국면(휴식 → 진행 → 완료) → 결과를 진행한다. 국면 규칙은 `scripts/stage/phases/`의 `PhaseRunner` 6종.
  - 공용 노드(적 풀·웨이브 디렉터·HUD·브리핑·결과 화면)는 `scenes/stages/common/stage_kit.tscn` 하나로 묶었다 → 새 맵 = 지형 + Phases + Player + StageKit.
  - `PhaseAnchor` 아래 `PhaseLights` 노드의 조명은 그 국면이 시작될 때 켜진다(1-4의 전원 복구).
  - `StageData.dark`면 손전등을 켠 채 시작하고, `unlocks_chapter`가 있으면 클리어 시 그 장이 열린다.
  - `StageData.enemy_sight_multiplier`는 대기 중인 적의 시야 거리에 곱한다(3-1 눈보라). `is_finale`면 결과 화면 뒤에 엔딩(`scenes/ui/ending.tscn`, 글은 `data/story/ending.tres`)으로 넘어간다.
  - `SentryPoint`는 잠입(보초)·보스전(보스)이 직접 쓰고, 그 밖의 국면에서는 시작할 때 그 자리에 적을 그대로 내놓는다(통로의 하이브 등 — 완료 조건에는 들어가지 않는다).
  - 환경 위험 `EnvHazard`(`scripts/stage/env_hazard.gd` + `EnvHazardData`): 상자 범위가 대기 → 예고 → 분출을 되풀이하며 범위 안의 플레이어와 적에게 피해를 준다. 맵의 `Hazards` 노드 아래에 둔다.
  - 약한 벽 `BreachWall`은 국면 노드 아래에 두고(체크포인트 복귀 시 복구) 내비메시에는 굽지 않는다.
  - `PhaseGate`는 물리 레이어 `gate`(6)를 쓴다. 내비메시 베이크는 `world`(1)만 읽으므로 문 자리에도 길이 이어진다.
- `WaveDirector`: 웨이브 정의(적 종류·수·간격·생성 지점 그룹)를 읽어 생성. **플레이어 시야 밖 생성 지점**만 사용. 동시 활성 적 상한 준수.
  - M2 구현: `WaveSetData`(웨이브 목록·상한·최소 거리) → `WaveData` → `WaveEntry`(씬·수·간격·그룹). 생성 지점은 `SpawnPoint`(Marker3D + group). "시야 밖" = 카메라 절두체 밖이거나 벽에 가림. 조건에 맞는 지점이 없으면 가장 먼 지점.
  - `SpawnPoint.exclusive`인 지점(지붕 저격 자리, 하이브 자리, 브리처의 벽 뒤)은 그 그룹을 지정한 웨이브 항목만 쓴다.
  - M3의 `StageData`가 방어 국면마다 `WaveSetData`를 참조한다.
- `ObjectiveTracker`: 국면 목표 진행 → 완료 시 다음 국면. 이벤트는 `EventBus`로.
  - M3에서는 별도 노드 없이 `StageController` + `PhaseRunner`가 맡는다 (`objective_changed`, `objective_marker_changed`, `phase_started/completed`).
- 체크포인트: 국면 시작 시 플레이어 상태(무기·탄약·체력) 스냅샷 저장.
  - 죽거나 국면에 실패(호위 대상 사망)하면 그 국면의 `Checkpoint` 위치에서 스냅샷 상태로 다시 시작한다. 적은 전부 회수, 그 국면의 목표물·보급 상자·호위 대상은 초기화, 이전 국면의 진행(열린 문 등)은 유지.
- 무전: 오토로드 `Radio`가 `RadioLine`(화자·대사·시간)을 줄 세워 자막으로 띄운다. 국면 시작·사건·완료 때 `PhaseData`의 대사를 재생.
- 결과 기록: `StageStats`(시간·처치·헤드샷·명중률·재시도).

### 3.6.1 난이도 · 별 · 수집품 (M9)
- 난이도: `GameState.RULES`(= `data/difficulty/{normal,hard,nightmare}.tres`, `DifficultyData`) 중 현재 것을 `GameState.rules()`로 읽는다. 적용 지점 — 적 체력(`Enemy.activate`), 받는 피해(`PlayerController.take_damage`), 예비 탄약(`PlayerProfile.build_weapon_data`), 웨이브 적 수(`WaveDirector._begin_wave`), 자동 회복(`PlayerVitals`), 체크포인트 횟수(`StageController.retries_left`), 클리어 크레딧.
- 별·도전 과제·수집품은 맵 생성기와 따로 `data/story/stage_extras.tres`(`StageExtraSet` → `StageExtraData` → `CollectibleData`)에 둔다. `tools/gen_stage_extras.py`가 글과 도전 과제를 담고, 수집품 위치는 스테이지 씬의 생성 지점에서 고른다.
- 별은 `PlayerProfile.record_clear`가 매긴다(비트: 1 클리어, 2 어려움 이상, 4 도전 과제). 수집품은 `StageController`가 맵에 `LorePickup`으로 놓고, 주우면 `PlayerProfile.collect_lore`가 바로 저장한다.

### 3.6.2 소리 (M9)
- 음원: `tools/gen_audio.py`가 `assets/audio/{sfx,ambient,music}/*.wav`와 `data/audio/sound_bank.tres`(`SoundBank` → `SoundEntry`: 음원들 · 버스 · 음량 · 음높이 흔들림 · 3D 거리)를 함께 만든다.
- 재생: `AudioManager.play(id)` / `play_at(id, 위치)`. 풀링된 재생기 2D 12개 · 3D 24개.
- 사건 → 소리는 `AudioManager`가 `EventBus`를 듣고 낸다(착탄 · 명중 · 적 사망/발각 · 줍기 · 목표 완료 · 클리어/실패 · 무전 · 보스). 위치가 필요한 것만 그 자리에서 직접 부른다(적의 공격·울음, 병사 총성, 폭발, 환경 위험, 발소리).
- 적의 소리는 `EnemyData.sound_set`(infected / soldier / creature) + `_growl` / `_attack` / `_death`.
- 환경음·음악: `AudioManager.enter_stage(stage)`(스테이지) / `enter_menu(음악)`(타이틀·정비·엔딩). 환경음은 `StageData.ambience` → 없으면 어두운 스테이지는 실내음, 그 외는 장별 기본값. 실내 환경음이면 총성·적 버스의 잔향을 켠다. 음악은 평소·전투 두 줄을 함께 돌리고 `combat`(웨이브 진행 또는 보스 생존)에 따라 섞는다.
- 음량: 설정의 `volume_*`이 버스 6개에 그대로 들어간다. 무전 중 음악 덕킹은 재생기 음량에서 처리한다.

### 3.7 저장
- `user://save.json`: 장·스테이지 진행, 별, 수집품, 크레딧·부품, 무기·강화, 설정.
- 저장 버전 필드 포함(이후 구조 변경 대비).
- M4 구현: `SaveManager`는 파일 입출력만, 내용은 오토로드 `PlayerProfile`이 `"profile"` 키 아래에 담는다(크레딧·부품·보유 무기·강화 단계·장비·특성·클리어 기록). 게임을 켜면 자동으로 읽고, 스테이지 클리어와 상점에서의 모든 변경마다 저장한다. 설정은 따로 `user://settings.cfg`(키 변경 포함).
- 별·수집품은 M9.

### 3.8 설정 · 입력
- M9: 설정 화면은 두 쪽(① 조작·그래픽·키 ② 소리·접근성). 접근성 옵션은 `Settings`의 `subtitle_background` · `hud_scale` · `hud_accent` · `aim_toggle` · `crouch_toggle` · `reduce_flashes`이고, 각 시스템이 `Settings.changed`를 듣고 적용한다. 시작 화면은 `scenes/ui/title.tscn`.
- InputMap 액션 기반, 키 변경 UI, 게임패드 지원.
  - M4 구현: 설정 화면(`SettingsMenu`)은 정비 화면과 일시정지 메뉴에서 연다. 감도·조준 감도·시야각·흔들림·목표 마커·자막 크기·음량 + 키보드/마우스 키 변경(게임패드 배치는 고정). 닫을 때 저장.
  - 메뉴 화면(정비·일시정지·설정)은 `MenuBuilder` + `scenes/ui/menu_theme.tres`로 코드에서 조립한다. 게임패드로도 포커스 이동·선택 가능.
- 그래픽 프리셋: 낮음/중간/높음/최고 + 개별 옵션(그림자, SSAO, 볼류메트릭 안개, 해상도 배율, FSR 업스케일, FPS 제한).

---

## 4. 성능 목표

| 항목 | 목표 |
|---|---|
| 기준 사양 (중간 프리셋) | GTX 1060급 또는 Apple M1, 1080p **60fps** |
| 최소 사양 (낮음 프리셋) | 내장 그래픽 1080p 30fps (해상도 배율·FSR 사용) |
| 동시 활성 적 | 일반 30, 1장 대규모 웨이브 최대 40 |
| 메모리 | 4GB 이하 |
| 스테이지 로딩 | 15초 이내 |

- 정적 조명은 **LightmapGI 베이크**, 그림자 드리우는 동적 조명 최소화.
- 메시 LOD(Godot 자동 LOD) + 오클루전 컬링 + 가시 범위 설정.
- 텍스처 기본 2K, VRAM 압축. 4K는 주인공 무기만.
- 오브젝트 풀링: 탄피·데칼·파티클·적.
- 디버그 오버레이(F3): FPS, 프레임 시간, 드로우콜, 활성 적 수.
- 측정: `godot --path . -s tools/benchmark.gd -- --preset=1` — 1-1 광장에 적 30마리를 세우고 평균·하위 1% fps 를 출력한다. **실제 GPU 가 있는 로컬에서만 의미가 있다.**
  - `--active [--kind=walker|rifleman|hound] [--enemies=40]`를 붙이면 적이 플레이어를 쫓는다. 물리 틱(AI·길 찾기·충돌) 시간이 함께 나오며, 이 값은 `--headless`로도 잴 수 있다. M10 측정(클라우드 VM): 워커 40 → 3.4ms, 소총수 16 → 2.1ms, 하운드 30 → 2.9ms.
- 깜빡이는 조명은 `FlickerData.fade_begin`(45m)부터 흐려져 꺼진다.

### 4.1 그래픽 구성 (M5)
- **재질**: 지형은 표면 이름(ground/wall/block/prop/marker)으로 재질을 고른다. `assets/materials/<이름>.tres`(ORMMaterial3D, 2K 알베도·노멀·ARM, 월드 트라이플래너 — 상자 크기와 무관하게 같은 밀도)가 있으면 그것을, 없으면 단색. 텍스처를 바꾸려면 `tools/assets_manifest.json`의 `use`만 고쳐 다시 받는다.
- **환경**: 스테이지마다 `data/graphics/env_*.tres`. 1장은 밤하늘 HDRI + 차가운 달빛 + 거리 안개 + 볼류메트릭 안개 + SSAO + 블룸 + AgX 톤매핑 + 채도 조정. `WorldEnvironment`는 `StageEnvironment` 스크립트로 `Graphics`에 등록된다.
- **조명**: 그림자를 드리우는 것은 달빛과 점광원 1개뿐. 화재·가로등·비상등은 `FlickerLight`(그림자 없음).
- **후처리**: 비네트·필름 그레인은 `scenes/ui/post_process.tscn`(HUD 아래 CanvasLayer).
- **소품(다듬기 ③)**: 그레이박스 상자 중 이름이 `PROP_RULES`(`tools/greybox/greybox_builder.gd`)에 맞는 것은 저장할 때 모형으로 바뀐다 — 상자의 `Mesh`를 지우고 `Prop` 노드(모델 인스턴스)를 상자 크기에 맞춰 넣는다. `fit`(늘여 맞춤) · `grid`(여러 개로 채움) · `tree`(높이 기준). 충돌체는 그대로라 내비메시와 엄폐 판정이 바뀌지 않는다. 모델은 `assets/models/<id>/`(glTF, 1K), 나무는 `scenes/props/pine_tree*.tscn`.
- **코드 모형(다듬기 ④)**: `CODE_RULES`에 맞는 상자는 코드로 꾸민다 — 건물(지붕 테두리 · 창문 · 문을 덧붙임), 트럭 · 버스(운전석 · 짐칸 · 바퀴로 교체), 컨테이너 · 화차(색 + 골 + 빗장), 탱크(원통). 반복되는 조각은 `InstancedMesh`(`scripts/graphics/instanced_mesh.gd`).
- **코드 모형(다듬기 ⑤)**: 남은 소품도 같은 방식 — 천막 · 발전기 · 냉각기 · 접시 · 안테나 · 헬기 · 개찰구 · 우물 · 수레 · 밸브 · 통나무 · 눈 더미는 교체, 기둥 · 문 · 분수 · 화단 · 하역장은 상자에 덧붙임. 벽 · 바닥 · 엄폐벽은 상자 그대로. 1인칭 손은 총기 생성기가 손바닥 · 손가락 · 엄지 조각으로 만든다.
- **프리셋**: `data/graphics/preset_{low,medium,high,ultra}.tres`. 고르면 개별 옵션(그림자·SSAO·볼류메트릭 안개·해상도 배율·FSR·안티에일리어싱·필름 그레인)에 값이 들어가고, 개별 옵션을 손대면 "사용자 지정"이 된다. FPS 제한은 프리셋과 무관.
- **라이트맵**: 맵에 `LightmapGI` 노드와 UV2 는 준비돼 있으나 **베이크는 에디터에서 해야 한다**(클라우드에는 GPU 가 없다). 그 전까지는 전부 실시간 조명.

---

## 5. 개발 환경 (클라우드 세션 포함)

- 클라우드 세션에는 Godot가 없다 → `tools/setup_godot.sh`가 공식 릴리스(godot-builds)에서 바이너리를 받아 SHA-512를 대조한 뒤 설치한다. export 템플릿(약 1GB)은 `--with-templates`를 줄 때만 받는다(M10에서 필요).
- 확인 명령 (헤드리스): **`tools/run_tests.sh`** 하나로 아래를 차례로 한다.
  - 프로젝트 임포트·스크립트 오류 검사: `godot --headless --path . --import` (오류가 있어도 0으로 끝나므로 로그를 검사)
  - 테스트: `godot --headless --path . -s addons/gut/gut_cmdln.gd` (설정은 `.gutconfig.json`)
  - 스모크: `tests/integration/`이 실제 씬을 띄워 입력을 넣고 오류 없이 도는지 확인한다
- CI: `.github/workflows/ci.yml`이 main 푸시·PR마다 같은 스크립트를 돌린다.
- 화면을 직접 볼 수 없으므로, **시각 확인이 필요한 작업은 `tools/screenshot.sh`**(xvfb + OpenGL 소프트웨어 렌더로 뷰포트 이미지를 `artifacts/`에 저장)로 남기고, 사용자가 로컬에서 최종 확인한다. `artifacts/`는 커밋하지 않는다.

---

## 6. 에셋 관리 (무료 유지)

GitHub LFS 무료 용량이 작으므로(약 1GB) 세 단계로 나눈다.

| 구분 | 위치 | Git 처리 |
|---|---|---|
| 코드·씬·Resource·작은 이미지 | 레포 | 일반 Git |
| 게임에 들어가는 최적화 에셋 (glb, 2K 텍스처, ogg) | `assets/` | **Git LFS**, 총량 **800MB 이하** 유지 |
| 원본·고해상도 (4K/8K 텍스처, HDRI 원본, wav 원본) | `assets_src/` | **커밋 금지** (gitignore). `tools/fetch_assets.py`로 받음 |

- Godot의 `.import` 파일은 커밋한다. `.godot/` 캐시는 커밋하지 않는다.
- 에셋 추가 시 `ASSETS_LICENSE.md`와 `tools/assets_manifest.json`을 함께 갱신.
  - `tools/fetch_assets.py`가 목록대로 받아 `assets/`에 넣고, 재질(.tres)을 만들고, `ASSETS_LICENSE.md`의 자동 생성 구간을 다시 쓴다. `--check`는 네트워크 없이 파일 유무만 본다. `--source-quality`는 4K 원본을 `assets_src/`에 받는다.
  - 현재 용량: 텍스처 5세트 + HDRI 1장 ≈ 45MB (LFS).
- 레포는 **비공개** 유지 (Mixamo 원본 재배포 금지 조건).

---

## 7. 마일스톤

원칙: **그레이박스로 재미를 먼저 검증 → 그다음 그래픽.** 각 마일스톤은 실행 가능한 상태로 끝낸다. 한 마일스톤 = 한 브랜치/PR.

| 단계 | 내용 | 완료 기준 |
|---|---|---|
| **M0** 뼈대 | Godot 프로젝트, 폴더 구조, 오토로드, `setup_godot.sh`, 테스트 프레임워크, .gitignore/LFS, CI(헤드리스 검사) | 클라우드에서 헤드리스 임포트·테스트 통과 |
| **M1** 플레이어·사격 | 이동 전부, 1인칭 카메라, 돌격소총 1종(히트스캔·반동·조준·재장전·탄약), 사격장 맵, 최소 HUD | 사격장에서 표적 맞히기, 반동·조준 체감 |
| **M2** 적·웨이브 | 워커·러너, 부위별 피격, 사망, 내비메시, `WaveDirector`, 방어 국면 | 그레이박스 맵에서 5웨이브 방어 |
| **M3** 스테이지 프레임워크 | 국면 6종, 체크포인트, 목표 UI, 브리핑·결과 화면, 무전 자막 시스템 | 1-1 그레이박스 10분 이상 처음부터 끝까지 플레이 |
| **M4** 무기·성장 | 권총·기관단총·산탄총, 투척물 2종, 상점·강화·퍼크, 저장/불러오기, 설정 메뉴 | 1-1 클리어 → 상점 → 재도전 루프 |
| **M5** 그래픽 1차 | `fetch_assets.py`(Poly Haven/ambientCG), 1-1 실사 재질·조명 베이크·안개·후처리, 그래픽 프리셋, 성능 목표 | 1-1이 실사풍으로 보이고 중간 프리셋 60fps |
| **M6** 1장 완성 | 감염자 6종, 1-2~1-5, 보스 브루트, 장 해금 | 1장 전체 클리어 가능 (약 1~1.5시간) |
| **M7** 2장 | 병사 AI(엄폐·측면·수류탄·분대), 무기 3종 추가, 잠입 국면, 2-1~2-5, 보스 카스텔 | 2장 전체 클리어 가능 |
| **M8** 3장 | 실험체 AI, 환경 위험, 3-1~3-5, 최종 암살, 엔딩 | 3장·엔딩까지 클리어 가능 |
| **M9** 완성도 | 사운드 믹싱, 스토리 연출(브리핑·무전·문서), 난이도 3단계, 별·수집품, 접근성 옵션 | 처음부터 끝까지 출시 수준 흐름 |
| **M10** 출시 | 최적화, Windows/macOS 내보내기, 처음 실행 안내, itch.io 페이지 자료(스크린샷·소개문) | itch.io 업로드 가능한 빌드 |

> 예상: M0~M4가 "게임이 되는지" 검증 구간. 이후 M5부터 실제 에셋(사람이 받아야 하는 Mixamo·Sketchfab 포함)이 필요하다.

---

## 8. 빌드 · 배포
- `export_presets.cfg`: Windows x86_64(실행 파일에 꾸러미 포함) / macOS(Universal, 임시 서명) / Linux x86_64. `tests/ tools/ docs/ store/ artifacts/ addons/gut/`은 제외.
- **`tools/export.sh [windows] [macos] [linux]`** — 임포트 검사 → 내보내기(`export/`) → 빌드 점검 → `builds/LastSignal-v<버전>-<플랫폼>.zip`. 둘 다 커밋하지 않는다.
  - 빌드 점검: 리눅스 빌드를 `--headless -- --smoke-test`로 띄우면 `SmokeTest`(`scripts/core/smoke_test.gd`)가 모든 스테이지·메뉴 씬을 차례로 열고 `SMOKE TEST OK`를 찍는다. 릴리스 빌드는 씬 경로 인자를 받지 않으므로 이 방법을 쓴다.
  - zip에는 `store/README_PLAYER.txt`(→ README.txt), `LICENSES.txt`(`tools/dump_licenses.gd`가 엔진에서 뽑는다), 글꼴·에셋 라이선스가 함께 들어간다.
- GitHub Actions `Release`(`.github/workflows/release.yml`): `v*` 태그 푸시 → `tools/export.sh` → 아티팩트.
- itch.io: `store/UPLOAD.md` — 확인 목록, 페이지 글(`itch_page_ko.md` / `itch_page_en.md`), 표지·스크린샷, butler 명령.
- 버전: `project.godot`의 `config/version`. 타이틀 오른쪽 아래에 `v버전 (커밋)` — 커밋 해시는 내보낼 때 `build_info.txt`로 넣는다.
- 처음 실행: `Settings.first_run_done`이 false면 타이틀이 `FirstRunGuide`를 띄운다. 창 설정(`fullscreen`, `vsync`)은 `Graphics.apply_window()` — 에디터 실행에서는 시작할 때 적용하지 않는다.
