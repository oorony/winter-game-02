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


func flocks() -> bool:
	return align > 0.0 or cohere > 0.0
