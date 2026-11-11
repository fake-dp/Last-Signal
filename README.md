# Last Signal

감염된 도시에서 시작해, 감염을 일으킨 자를 끝까지 추적해 암살하는 1인용 실사풍 웨이브 생존 FPS.
Godot 4 · Windows / macOS.

- 기획: [docs/PLANNING.md](docs/PLANNING.md)
- 디자인: [docs/DESIGN.md](docs/DESIGN.md)
- 개발: [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md)
- 작업 지침: [CLAUDE.md](CLAUDE.md)
- 진행 기록: [docs/PROGRESS.md](docs/PROGRESS.md)

## 실행

1. Godot **4.7.2 stable** 설치 (리눅스/맥: `tools/setup_godot.sh`, Windows: 공식 사이트에서 같은 버전).
2. `git lfs pull` (폰트 등 `assets/` 파일).
3. Godot 에디터로 `project.godot`을 열고 F5 — 정비 화면(상점)이 뜨고, "출격"으로 스테이지에 들어간다(1장: 1-1 ~ 1-5 + 보스, 순서대로 열린다). 다른 맵은 씬을 열어 F6: 방어 훈련 `greybox_defense/`, 호위·잠입 훈련 `phase_sandbox/`, 사격장 `shooting_range/`.

검사: `tools/run_tests.sh` (헤드리스 임포트 + 테스트).
