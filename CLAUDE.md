# CLAUDE.md

중세 판타지 도트 성벽 디펜스 (제목 미정). Godot 4.8 Standard, GDScript, 2D, 2인 협업.

**작업 전에 읽을 것:** [planning.md](planning.md)(기획), [docs/architecture.md](docs/architecture.md)(설계 규약)

## 실행과 검사
Godot: `C:\tools\godot\godot.exe` (콘솔 출력용 `godot_console.exe`)

```powershell
# pull하거나 브랜치를 바꾼 뒤 먼저 실행. 안 하면 새 class_name을 못 찾는 가짜 에러가 난다
godot_console --headless --path . --import
# 테스트 전부
godot_console --headless --path . res://tests/run_tests.tscn
# 메인 씬 실행 확인
godot_console --headless --path . --quit-after 180
# 에디터
godot --path . -e
```
Git Bash에서는 `bash tests/ci.sh /c/tools/godot/godot_console.exe` 하나로 GitHub와 같은 검사를 돌린다.
출력에 `ERROR`가 있으면 고친 뒤 커밋한다.

## GDScript 스타일
- 정적 타입을 쓴다: `var speed: float = 200.0`, `func hit(amount: float) -> void:`
- 파일·변수·함수는 `snake_case`, 클래스는 `PascalCase`, 상수는 `UPPER_SNAKE_CASE`
- 멀리 있는 노드를 경로로 찾지 말고 `@export`와 시그널을 쓴다
- 숫자는 코드에 쓰지 않고 `data/`의 `.tres`에 넣는다

## 협업 규칙
1. `main`에 직접 push하지 않는다. `feat/`, `fix/`, `docs/` 브랜치에서 작업한다
2. 새 브랜치는 항상 최신 `main`에서 만든다. **다른 PR 위에 쌓지 않는다.** 앞 이슈가 필요하면 병합을 기다린다
3. PR은 여러 개 열어도 된다. 단, 열린 PR과 같은 파일을 고쳐야 하면 그 PR이 병합될 때까지 기다린다. PR이 병합되면 남은 PR에 최신 `main`을 합치고 다시 검사한다. 상대 PR이 열려 있으면 새 작업보다 리뷰를 먼저 한다
4. 이슈를 끝내는 PR은 본문에 `Closes #번호`를 적는다
5. PR을 열면 `gh pr merge --auto --squash`로 자동 병합을 예약한다. 검사를 통과하고 상대가 승인하면 병합된다
6. 폴더 담당은 architecture.md 5번을 따른다
7. 화면이 바뀌는 PR은 캡처를 붙이고, 리뷰하는 사람은 **2분 정도 직접 해보며 제대로 작동하는지 확인한 뒤** 승인한다. 재미있는지, 불편한지는 Claude가 판단하지 않고, 버전을 다 만든 뒤 사람(진오나 세진)이 판단한다

## 기능을 만든 뒤
무엇을 왜 그렇게 짰는지 3줄로 설명한다. PR 본문에도 넣는다. 처음 나온 문법이나 노드가 있으면 함께 설명한다.
