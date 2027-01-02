class_name Behavior
extends Resource
## 유닛에 끼우는 행동 부품 (docs/combat.md 5번). UnitData.behavior를 비우면 가까운 상대에게 곧장 가고, 무리를 짓지 않는다.
## 날기는 UnitData.place를 공중으로, 분리의 간격은 UnitData.body_radius로 정한다.

## 노리는 상대. WEAKEST와 TOUGHEST는 지금 남은 체력으로 본다. BUILDING은 유닛을 무시하고, 붙잡히지 않는다. HOLE은 아무리 멀어도 뚫린 구멍으로 간다
enum Aim { NEAREST, WEAKEST, TOUGHEST, WALL_TOP, BUILDING, HOLE }
## 다가가는 법: 곧장, 거리두고 쏘기, 옆으로 돌기, 돌아다니기
enum Approach { STRAIGHT, KEEP_RANGE, FLANK, WANDER }

@export_group("노리는 상대")
## 앞에 적은 것부터 찾는다. 노릴 상대가 없으면 다음 것으로 넘어가고, 모두 없으면 가까운 상대를 노릴 때와 같다
@export var aims: Array[Aim] = []
## 약한 유닛, 튼튼한 상대, 성벽 위를 이만큼 안에서 찾는다 (px). 0이면 전장 전체. 아군은 이것 대신 알아채는 사거리를 쓴다
@export var aim_range: float = 0.0

@export_group("다가가는 법")
@export var approach: Approach = Approach.STRAIGHT
## 거리두고 쏘기: 상대가 이보다 가까우면 물러난다 (px). 때리는 사거리보다 짧아야 한다
@export var keep_distance: float = 0.0
## 옆으로 돌기: 상대에게서 옆으로 이만큼 떨어진 곳을 향해 가다가, 가까워지면 좁혀 온다 (px)
@export var flank_width: float = 0.0
## 돌아다니기: 가려는 쪽에서 좌우로 꺾이는 가장 큰 각도 (도)와, 왼쪽과 오른쪽을 한 번 오가는 시간 (초)
@export_range(0.0, 80.0) var wander_angle: float = 0.0
@export var wander_time: float = 1.0

## 바리케이드를 비껴가려고 옆으로 돌아가는 가장 먼 거리 (px). 이보다 많이 돌아야 하면 길이 막힌 것으로 보고 곧장 가서 친다. 0이면 비껴가지 않는다
@export var sidestep_reach: float = 0.0
## 성벽은 치지 못해서, 구멍이 없으면 성문으로 가서 성문만 친다
@export var gate_only: bool = false

@export_group("무리")
## 같은 이름끼리 한 무리다. 비우면 같은 유닛끼리
@export var pack: StringName = &""
## 정렬과 결합의 세기. 1이면 가려는 곳으로 가는 힘과 같다. 싸우는 동안에는 꺼진다
@export var align: float = 0.0
@export var cohere: float = 0.0
## 이 무리의 대장인지
@export var is_leader: bool = false
## 대장에게서 이만큼 넘게 떨어지면 대장에게 간다 (px). 0이면 따르지 않는다
@export var follow_distance: float = 0.0
## 여럿이 물기: 이만큼 안의 같은 무리가 같은 상대를 노리면 한 마리마다 피해가 이 비율만큼 커진다 (px, 비율). 0.2 = 20%
@export var gang_radius: float = 0.0
@export var gang_power: float = 0.0
## 많아도 이만큼까지만 센다
@export var gang_limit: int = 0

@export_group("돌진")
## 이만큼 안에 상대가 있고 아직 때릴 수 없으면 돌진한다 (px). 0이면 돌진하지 않는다
@export var charge_range: float = 0.0
## 달리기 전에 멈춰 있는 시간과, 한 번 돌진한 뒤 다시 할 때까지의 시간 (초)
@export var charge_ready_time: float = 0.0
@export var charge_rest_time: float = 0.0
## 달리는 빠르기와 부딪힐 때 피해의 배율
@export var charge_speed_rate: float = 1.0
@export var charge_power: float = 1.0
## 부딪힌 상대가 밀려나는 거리. push와 같은 방법으로 잰다
@export var charge_push: float = 0.0

@export_group("그 밖의 특별 행동")
## 스쳐지나가기: 유닛을 때릴 때마다 이만큼 빠졌다가 다시 온다 (초). 0이면 빠지지 않는다
@export var dodge_time: float = 0.0
## 밀어내기: 때릴 때 상대를 뒤로 미는 거리 (px). 무게가 1인 상대의 거리이고, 무게로 나눈 만큼 민다
@export var push: float = 0.0
## 발 구르기: 이만큼 걸을 때마다 발을 디뎌서, 둘레 step_radius 안의 땅 위 상대를 step_push만큼 민다 (px). push와 같은 방법으로 잰다. 0이면 구르지 않는다
@export var step_length: float = 0.0
@export var step_radius: float = 0.0
@export var step_push: float = 0.0
## 뒷줄로 뛰기: 이만큼 안에 있는 뒤쪽 유닛에게 뛴다 (px). 앞줄이 이 거리의 절반 안에 들어오면 한 번만 뛴다. 0이면 뛰지 않는다
@export var leap_range: float = 0.0
@export var leap_speed: float = 0.0
## 내려앉기: 날아와 성벽 위에 내려앉아 싸우고, 때릴 상대가 없으면 다시 날아 왕의 건물로 간다. UnitData.place가 공중인 유닛에게만 켠다
@export var perches: bool = false
## 내려앉았던 유닛이 땅에 내려와 걷기 시작하는 곳. 성벽에서 왕의 건물까지의 비율이다. 0.5 = 절반
@export_range(0.0, 1.0) var land_at: float = 0.0
## 도망: 체력이 이 비율 아래로 내려가면 이만큼 물러난다 (초). 한 번만 한다
@export_range(0.0, 1.0) var flee_hp: float = 0.0
@export var flee_time: float = 0.0
## 사기가 있어서, 대장이 죽거나 동료가 한꺼번에 많이 죽으면 물러나는지. 아인과 야수만 켠다. 숫자는 data/battle.tres
@export var gets_scared: bool = false


func flocks() -> bool:
	return align > 0.0 or cohere > 0.0
