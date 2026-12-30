class_name StrangerRules
extends Resource
## 이주민 가운데 눈에 띄는 한 명에 쓰는 숫자와 문장. 값은 data/strangers.tres에서 바꾼다. 규칙은 docs/events.md 3번

@export_group("정체")
## 무리에 첩자나 숨은 정예가 있을 확률. 나머지는 평범한 사람이다
@export_range(0.0, 1.0) var spy_chance: float = 0.0
@export_range(0.0, 1.0) var elite_chance: float = 0.0
## 숨은 정예의 등급마다 나오는 정도
@export var elite_grades: Dictionary[Combat.Grade, float] = {}

@export_group("문장")
## 첩자와 정예가 평범한 문장으로 나올 확률
@export_range(0.0, 1.0) var plain_hint: float = 0.0
## 중의적인 문장으로 나올 확률. 나머지는 자기 문장이다
@export_range(0.0, 1.0) var spy_vague_hint: float = 0.0
@export_range(0.0, 1.0) var elite_vague_hint: float = 0.0
## 서류에서는 뒤에 "고 합니다"가 붙는다
@export var hints: Dictionary[Stranger.Hint, PackedStringArray] = {}

@export_group("행동의 결과")
## 고른 뒤 결과가 오기까지 걸리는 날
@export var result_days: int = 1
## 평범한 사람이나 정예를 가뒀을 때 떨어지는 사기
@export var jail_drop: float = 0.0
## 평범한 사람에게 일을 맡겼을 때 받는 나무와, 대신 떨어져 죽을 확률
@export var work_wood: int = 0
@export_range(0.0, 1.0) var fall_chance: float = 0.0
## 첩자가 훔치는 금화. 일을 맡겼을 때와 모른 척했을 때
@export var work_gold: int = 0
@export var ignored_gold: int = 0
## 일을 맡은 첩자가 깎는 성문의 체력(최대 체력의 비율)과, 그래도 남는 체력
@export_range(0.0, 1.0) var gate_damage: float = 0.0
@export_range(0.0, 1.0) var gate_left: float = 0.0

@export_group("첩자의 처벌")
## 처형하면 하루 뒤 떨어지는 사기와, 추방하면 하루 뒤 오르는 사기
@export var execute_drop: float = 0.0
@export var exile_gain: float = 0.0
## 추방한 첩자가 적에게 알릴 확률과, 그때 이번 웨이브에 늘어나는 적의 비율
@export_range(0.0, 1.0) var betray_chance: float = 0.0
@export var betray_share: float = 0.0
