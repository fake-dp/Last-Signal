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
3. Godot 에디터를 실행 → "가져오기(Import)"로 이 폴더의 `project.godot`을 연다 (처음 열 때 에셋을 임포트하느라 1~2분 걸린다).
4. **F5**(맥: ⌘B, 또는 오른쪽 위 ▶) — 타이틀 화면이 뜬다. "새 게임" → 정비 화면 → "출격" → 브리핑에서 Enter.
   - 스테이지는 1-1부터 순서대로 열린다(1장 6개 → 2장 6개 → 3장 6개 → 엔딩).
   - 조작: WASD 이동 · 마우스 사격/조준 · R 재장전 · F 상호작용 · Shift 질주 · Ctrl 앉기 · Q/E 기울이기 · 1·2 무기 교체 · G 수류탄 · 4 화염병 · T 손전등 · Esc 일시정지.
   - 난이도·기록 보관함은 정비 화면 위쪽, 음량·접근성은 설정의 "소리 · 접근성" 쪽.
   - 특정 맵만 보려면 씬을 열어 F6: `scenes/stages/ch2_1/ch2_1.tscn` 등. 훈련용 맵: `greybox_defense/`, `phase_sandbox/`, `shooting_range/`.

검사: `tools/run_tests.sh` (헤드리스 임포트 + 테스트).

## 배포 빌드

```bash
tools/export.sh
```

`builds/LastSignal-v<버전>-{windows,macos,linux}.zip`이 만들어진다(Godot과 export 템플릿이 없으면 알아서 받는다). 한 플랫폼만: `tools/export.sh macos`.
itch.io에 올리는 순서와 올리기 전 확인 목록은 [store/UPLOAD.md](store/UPLOAD.md).
