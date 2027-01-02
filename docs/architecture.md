# 설계 규약

진오와 세진이 각자 Claude Code로 따로 만들어도 합쳐지도록 정한 약속이다. 바꾸고 싶으면 이 문서를 먼저 PR로 고친다.

## 1. 가장 중요한 약속: 계산과 화면을 나눈다

```
진오: 배치 화면 ──Array[Zone]──▶ 세진: BattleSim (계산만) ──units, events──▶ 진오: 전투 보기 (그리기만)
```

| | BattleSim | 전투 보기 |
|---|---|---|
| 하는 일 | 이동, 공격, 피해, 상태, 승패 | 네모와 효과 그리기, 정지·배속 |
| 노드 사용 | 안 씀 (`RefCounted`) | 씀 |
| 결과를 바꾸나 | 바꿈 | **절대 안 바꿈** |

이렇게 나누면 화면 없이 전투를 수백 번 돌려 난이도를 확인할 수 있고, 그림이 바뀌어도 전투는 그대로다.
그래서 전투에는 `Area2D`나 물리 엔진을 쓰지 않는다. 거리는 직접 계산한다.

## 2. BattleSim이 지킬 모양

```gdscript
class_name BattleSim extends RefCounted     # scripts/sim/battle_sim.gd
const TICK: float = 0.05                    # 한 번 step()에 흐르는 시간 (1초에 20번)

var units: Array[BattleUnit]                # 살아 있는 아군과 적
var events: Array[Dictionary]               # 이번 step에 일어난 일. step()마다 비우고 새로 채움
var flying: Array[Shot]                     # 날아가고 있는 화살과 마법. 맞거나 사라지면 빠짐
var result: Combat.Result
var keep_hp: float                          # 왕의 건물 체력
var wall: BattleWall                        # 성벽 11칸
var was_breached: bool                      # 적이 한 번이라도 성벽 안으로 들어왔는지
var was_keep_hit: bool                      # 적이 한 번이라도 왕의 건물을 쳤는지

func setup(zones: Array[Zone], wave: WaveData, random_seed: int, old_wall: BattleWall = null) -> void   # old_wall을 넘기면 그 피해가 이어짐
func step() -> void
```

```gdscript
class_name BattleUnit extends RefCounted    # scripts/sim/battle_unit.gd
var uid: int                                # 전투 안에서 겹치지 않는 번호
var data: UnitData
var is_enemy: bool
var position: Vector2                       # 발끝 위치
var place: Combat.Place                     # 지금 있는 곳: 지상, 성벽 위, 공중. 전투 중에 바뀔 수 있음
var target_uid: int                         # 노리는 상대의 uid. 없으면 0
var targets_keep: bool                      # 적이 지금 왕의 건물을 노리는지
var angry_uid: int                          # 왕의 건물을 노리다가 나를 때려서 쫓는 유닛의 uid. 없으면 0
var taunted_by: int                         # 나를 도발한 유닛의 uid. effects에 taunt가 있는 동안에만 씀
var blocked_by: int                         # 나를 붙잡은 유닛 가운데 싸울 상대의 uid. 없으면 0
var blocking: int                           # 지금 막고 있는 수. data.block까지 참
var move: BattleUnit.Move                   # 하고 있는 특별 행동: 없음, READY(돌진하려고 멈춤), CHARGE(돌진), LEAP(뛰기), WITHDRAW(물러나기)
var hp: float
var kills: int                              # 쓰러뜨린 적의 수
var damage_dealt: float                     # 준 피해. 화상과 출혈은 넣고, 성벽과 왕의 건물에 준 것은 뺌
var damage_blocked: float                   # 막은 피해. 방어력과 내구력으로 줄어들기 전의 세기
var lowest_hp: float                        # 지금까지 가장 낮았던 체력. 시작할 때 체력은 start_hp
var status: Dictionary                      # Combat.Status -> float
var mana: float                             # 지금 마나. data.mana_max까지 참. data.mana_skill이 없는 유닛은 늘 0
```

```gdscript
class_name Shot extends RefCounted          # scripts/sim/shot.gd
var shooter: BattleUnit                     # 쏜 유닛. 먼저 쓰러졌을 수 있음
var target: BattleUnit
var skill: SkillData                        # 화살인지 마법인지는 skill.school로 앎
var position: Vector2                       # 지금 있는 자리. 발끝 높이라서 몸 가운데로 띄워 그림
```

```gdscript
class_name BattleWall extends RefCounted    # scripts/sim/battle_wall.gd
enum State { WHOLE, BROKEN, COLLAPSED }     # 멀쩡함, 부서져서 구멍이 남, 무너짐
func state_of(cell: int) -> State           # 칸 번호는 왼쪽부터 0~10
func hp_ratio(cell: int) -> float           # 남은 체력의 비율 (1~0). 성문 4~6번은 항상 같음
func repair(cell: int) -> void              # 멀쩡하게 고침. 드는 날과 금화는 RepairRules(data/repair.tres)
```

`events`의 모양 (`type`은 항상 있음)

| type | 함께 들어가는 값 |
|---|---|
| `&"attack"` | `from: int`, `to: int`, `skill: SkillData`. **맞은 순간**에 나옴. 화살과 마법은 쏜 뒤 날아가서 맞을 때 나오므로, `from`이 이미 쓰러졌을 수 있음 |
| `&"status"` | `uid: int`, `name: StringName` (`burn`, `slow`, `freeze`, `bleed`, `stun`, `crack`, `taunt`, `weak`, `cure`). `cure`는 물약에 맞은 아군에게 나오고, 낫는 중에 또 맞아도 다시 나옴. 그동안 `BattleUnit.has_effect(&"cure")`가 `true` |
| `&"skill"` | `uid: int`, `skill: SkillData`. 마나가 가득 차서 스킬을 쓴 순간. 맞은 상대는 이어지는 `attack`에 나옴. 이어서 쏘는 스킬은 첫 발에만, 도발과 아군에게 던지는 물약은 `attack` 없이 나옴. 물약은 꺼낸 순간이고, 노린 아군은 `BattleUnit.brew_uid` |
| `&"pour"` | `uid: int`, `at: Vector2`, `skill: SkillData`. 기름솥이 부은 순간과 부은 자리. 맞은 적은 이어지는 `attack`에 나옴. 이미 부은 솥은 `BattleUnit.has_poured`가 `true` |
| `&"recoil"` | `uid: int`, `to: int`, `cell: int`. 대포가 쏜 순간, 노린 상대, 반동으로 닳는 성벽 칸 |
| `&"step"` | `uid: int`, `count: int`. 골렘처럼 무거운 적이 발을 디딘 순간과 지금까지 디딘 수(`Behavior.step_length`마다 한 번). 둘레의 상대가 조금 밀림 |
| `&"charge"` | `uid: int`, `count: int`. 날려 보낸 새가 돌아와 평타가 `count`번 강해진 순간. 날고 있는 새는 `birds`에 있음(`Bird`, `scripts/sim/bird.gd`) |
| `&"circle"` | `uid: int`, `to: int`, `from: Vector2`. 강해진 평타를 치며 상대의 오른쪽 뒤로 돌아간 순간. `from`은 치기 전의 자리이고, 전투에서는 한 번에 옮겨 감 |
| `&"burst"` | `uid: int`, `at: Vector2`, `place: Combat.Place`, `skill: SkillData`. 아군에게 던진 물약이 터진 순간과 그 자리(땅인지 성벽 위인지). 던진 `uid`는 이미 쓰러졌을 수 있음. 날고 있는 물약은 `potions`에 있음(`Potion`, `scripts/sim/potion.gd`). 적에게 던지는 평타는 `flying`에 있고 `attack`이 나옴 |
| `&"death"` | `uid: int` |
| `&"wall_break"` | `cell: int`. 성문이 부서지면 4, 5, 6번이 하나씩 나옴 |
| `&"wall_collapse"` | `cell: int` |

- 배속은 `step()`을 더 자주 부르는 것이고, 정지는 안 부르는 것이다. `TICK`은 바꾸지 않는다.
- 땅 위의 유닛은 서로 겹치지 않는다. 자리의 크기는 `UnitData.body_radius`이고, 계산은 `Crowd`(`scripts/sim/crowd.gd`)가 맡는다. 성벽 위의 유닛은 세지 않는다. 사거리는 몸 바깥부터 재므로(`BattleUnit.distance_to`) 큰 적과도 붙으면 닿는다.
- 근접 유닛은 저지 수(`UnitData.block`)만큼 적을 붙잡는다. 큰 적은 여럿이 저지 수를 합쳐 붙잡는다(`blockers`). 붙잡힌 적의 `blocked_by`가 그중 싸울 상대의 uid이고, 지금 막고 있는 수는 `blocking`이다. 성벽 밖에서 붙잡히지 않은 적은 유닛을 지나쳐 성벽으로 간다.
- 정예는 평타(`UnitData.skills`)를 칠 때와 맞을 때 마나가 차고, 가득 차면 `UnitData.mana_skill`을 한 번 쓴다. 스킬을 비운 유닛은 평타만 친다. 차는 양은 `data/battle.tres`에 있다.
- 행동 부품(`Behavior`)은 `BattleSim`의 "행동 부품" 부분이 읽는다. 정렬과 결합은 `Flock`(`scripts/sim/flock.gd`)이 맡고, 싸우는 동안에는 꺼진다.
- 특별 행동과 적의 사기도 `Behavior`에 적고, `BattleSim`의 "특별 행동과 적의 사기" 부분이 맡는다. 돌진하거나 뛰거나 물러나는 동안(`BattleUnit.slips_by()`)은 저지되지 않고, 도발에 걸리면 뛰는 중이 아닌 한 그만둔다. 뛰는 동안은 `place`가 공중이다. 밀린 유닛은 `BattleConfig.push_speed`로 미끄러진다.
- 화살과 마법은 `SkillData.flight_speed`의 빠르기로 상대를 따라 날아가고, 닿을 때 피해와 상태가 들어간다. 날아가는 동안 상대가 쓰러지면 사라진다. 근접 공격처럼 0이면 바로 맞는다. 적이 성벽과 왕의 건물을 칠 때는 날아가지 않고 바로 맞는다.
- 난수는 `random_seed`로 만든 `RandomNumberGenerator`만 쓴다. 같은 배치와 같은 seed면 결과가 항상 같아야 한다.

병사 한 명 한 명은 `Soldier`(레벨, 경험치, 잠재력, 지금 체력)이고, `Roster`가 모두 들고 있다. `Soldier.unit`은 그 병사만의 `UnitData`라서 배치에 그대로 넣는다. 자라도 같은 것이라 배치한 자리가 어긋나지 않는다.

```gdscript
var soldier: Soldier = roster.recruit(kind)  # 새 병사. soldier.unit을 대기 목록에 넣음
roster.start_battle(sim)                     # sim.setup() 바로 뒤. 다친 체력을 넘김
roster.finish_battle(sim)                    # 웨이브를 막은 뒤 한 번. 체력, 경험치, 쓰러진 병사
roster.end_day(is_fed)                       # 하루마다 회복. 병사가 굶었으면 false
```

훈련은 `TrainingGround`가 맡는다. 칸(`places`)마다 `Trainee`가 하나씩 있다. `add_farmer()`와 `train()`으로 넣고 `take_out()`으로 빼며, 하루가 끝날 때 `end_day()`가 칸마다의 결과를 돌려준다. 훈련이 끝난 농부는 `graduate()`로 병종을 고른다. 사람마다 걸리는 날이 다르고 중간에 뺄 수 있어서 `DayJob`을 쓰지 않는다.

```gdscript
# 웨이브를 막은 뒤. 싸운 유닛은 훈련으로 얻은 경험치의 일부를 받고 칸에서 나온다
training.finish_battle(roster.finish_battle(sim))
```

여관은 `Inn`이 맡는다. 웨이브를 막아 낸 뒤에만 `welcome()`으로 손님을 바꾸고, `hire()`가 성공하면 그 정예를 `Roster.add()`와 `Morale.join()`에 넣는다.

건설소와 대장간의 사람은 `Crew`가 들고 있고, 한 명은 `Crafter`다. 수리, 건설, 제작이 돌려준 `DayJob`을 `Crew.work_on()`에 넘기면 기술만큼 날이 줄고, 끝나면 경험치를 얻는다. 첫 일을 시작할 때 기술자가 되어 `Village.people`에서 빠진다.

## 3. 전장 좌표
전장은 가로 1600, 세로 2200. y가 작을수록 위(적진)다. 상수는 `scripts/data/field.gd` 한 곳에만 둔다.

| 이름 | 값 | 뜻 |
|---|---|---|
| `Field.SIZE` | (1600, 2200) | 전장 크기 |
| `Field.SPAWN_Y` | 100 | 적이 나타나는 높이 |
| `Field.WALL_Y` | 1000 | 성벽 |
| `Field.GATE_X` | 800 | 성문 가운데 |
| `Field.WALL_CELLS` | 11 | 성벽 칸 수. 왼쪽부터 0번, 성문은 4~6번 |
| `Field.KEEP_BASE` | x 605~995, y 1780~1900 | 왕의 건물이 땅에 닿은 자리. 적이 여기에 닿아 때린다 |
| `Field.KEEP` | (800, 1840) | 그 자리의 가운데 |

화면에서는 마을 그림 위의 자리로 바꿔 그린다. 그리는 곳과 누르는 곳 모두 `FieldSpot`(`scripts/battlefield/field_spot.gd`)만 쓰고, 유닛마다 따로 더하거나 빼지 않는다.

## 4. 공통 데이터 (`scripts/data/`)
이미 만들어져 있다. 양쪽이 함께 쓰므로 바꾸려면 PR 본문에 적는다.

| 클래스 | 내용 |
|---|---|
| `Combat` | 공격 유형, 마법 계열, 상태 같은 종류 이름 |
| `CombatType` | 물리 유닛의 전투 유형 여섯 가지. 방어관통력의 배율과 내구력, 탱커인지(`is_tank`). 값은 `data/combat_types/` |
| `StatBlock` | 능력치 |
| `BodyMaterial` | 몸의 재질: 상태가 쌓이는 배율, 시작 상태 |
| `SkillData` | 기술 하나. 한 명, 범위(`AREA`), 연쇄(`CHAIN`)가 구현되어 있다 |
| `UnitData` | 유닛 한 종류 (일반, 정예, 적 공통). `hits`는 때릴 수 있는 곳(지상, 성벽 위, 공중, 건물)이고, 근접은 성벽 위에 서면 `hits_from_wall`을 쓴다. 건물만 고른 적은 유닛을 쫓지 않고 왕의 건물로 가며, 닿는 유닛은 약하게 친다(`BattleConfig.rush_hit_rate`). `body_radius`는 전투에서 몸이 차지하는 자리, `block`은 저지 수, `block_cost`는 적이 차지하는 저지 수, `weight`는 무게다. `notice_range`는 알아채고 다가가는 사거리(0이면 제자리에서 싸움), `is_tank`는 적의 탱커 표시다. `aura_power`가 있으면 옆에 있는 같은 편의 피해를 키운다 |
| `Behavior` | 행동 부품: 노리는 상대(`aims`, 앞에 적은 것부터), 다가가는 법(`approach`), 바리케이드 비껴가기(`sidestep_reach`), 성문만 치기(`gate_only`), 무리(`align`, `cohere`, `follow_distance`), 여럿이 물기(`gang_power`), 특별 행동(돌진 `charge_range`, 스쳐지나가기 `dodge_time`, 밀어내기 `push`, 뒷줄로 뛰기 `leap_range`, 내려앉기 `perches`, 도망 `flee_hp`), 사기(`gets_scared`). `UnitData.behavior`에 끼우고, 비우면 가까운 상대에게 곧장 간다. 날기는 `UnitData.place`를 공중으로 한다 |
| `TownLayout` | 마을의 자리표(`town_layout.json`)와 집이 비키는 규칙. `shown(spots)`에 서 있는 건물의 자리를 넘기면 보이는 집을 돌려준다. 단위는 도트다 |
| `TownPlan` | 이번 판의 건물이 서 있는 자리와 놓고 옮기는 규칙. `RunState.town`이 들고 있다. `move()`는 공짜이고, `build()`가 놓는 순간 금화를 내고 `DayJob`을 돌려준다 |
| `WaveEntry`, `WaveData` | 웨이브 구성. `WaveEntry.leader`를 넣으면 몰려오는 무리마다 첫 하나가 대장이 된다. `UnitData.mate`에 다른 적을 넣고 `WaveEntry.mate_share`를 정하면 그 비율만큼 섞여 나온다(골렘과 가고일). `WaveData.kinds()`는 나오는 적의 종류, `is_mixed()`는 두 유형이 섞여서 온 웨이브인지다 |
| `Zone` | 배치 구역. 유닛마다 놓인 칸(`cells`)과 전투에서 설 자리(`spots()`). 두 줄이고 성벽 한 칸 8, 성벽 앞 132, 왕의 건물 앞 40자리. `units`는 직접 고치지 않고 `place`, `add`, `remove_at`, `clear`를 쓴다. 방어시설은 `defenses`에 따로 있고 `place_defense`, `remove_defense`를 쓴다 |
| `Defense`, `DefenseData` | 방어시설 하나와 그 종류. 전투에서 움직이지 않는 `BattleUnit`(`defense`가 있음)으로 서고, `BattleSim.defenses`에 부서진 것까지, `crews`에 탄 병사가 남는다. 전투는 `Defense`를 바꾸지 않으므로, 웨이브를 막은 뒤 `Forge.finish_battle(sim, zones)`을 불러 결과를 옮긴다 |
| `Field` | 전장 좌표 |

체력, 공격력 같은 숫자는 코드에 쓰지 않고 `data/`의 `.tres`에 넣는다.

## 5. 폴더 담당
| 경로 | 담당 |
|---|---|
| `scripts/sim/`, `data/` | 세진 |
| `scenes/battlefield/`, `scripts/battlefield/`, `scenes/placement/`, `scripts/placement/`, `ui/` | 진오 |
| `scripts/data/`, `scenes/main.tscn`, `project.godot`, `tests/` | 공동 |

- 남의 폴더는 고치지 않고 이슈로 부탁한다.
- `main.tscn`에는 만든 씬을 인스턴스로만 넣고, 바꿨으면 PR 본문에 적는다.

## 6. 테스트
`tests/test_이름.gd`를 만들고 `TestCase`를 상속한 뒤 `test_`로 시작하는 함수를 쓰면 자동으로 실행된다.

난이도를 바꿀 때는 `tests/balance.gd`로 배치마다 몇 웨이브까지 막는지 표를 뽑는다. 쓰는 법은 파일 맨 위에 있다. CI에서는 돌지 않는다.

```gdscript
extends TestCase

func test_addition() -> void:
	check(1 + 1 == 2, "더하기가 맞음")
	check_near(0.1 + 0.2, 0.3, 0.001, "소수 비교")
```

## 7. 며칠 걸리는 일
공사, 정찰, 수리는 모두 `DayJob`(`ui/day_job.gd`)으로 만든다. 날을 따로 세지 않는다.

```gdscript
var job: DayJob = DayJob.new("성벽 수리", 3)   # 하루를 세 번 끝내면 다 됨
job.finished.connect(_on_repaired)             # 다 된 날에 한 번 불림
state.jobs.append(job)                         # state는 RunState. 웨이브가 지나도 이어짐
```

- `finished`에 연결한 함수가 `job` 자신을 붙잡으면 메모리에서 지워지지 않는다. 필요한 값만 넘긴다.
- 이번에 올 적은 준비 첫날에 `RunState.wave`로 정해진다. 정찰은 이것을 읽는다.
