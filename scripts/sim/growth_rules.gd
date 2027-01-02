class_name GrowthRules
extends Resource
## 병사와 정예가 자라고 회복하는 데 쓰는 숫자. 값은 data/growth.tres에서 바꾼다. 규칙은 docs/training.md

@export_group("레벨")
## 1레벨에서 2레벨이 되는 데 필요한 경험치
@export var first_exp: float = 100.0
## 레벨이 하나 오를 때마다 더 필요한 경험치
@export var exp_step: float = 0.0

@export_group("전투 경험치")
## 웨이브에 나가 살아남으면 얻는 양
@export var battle_exp: float = 0.0
@export var kill_exp: float = 0.0
## 생사의 고비를 넘기면 얻는 양
@export var close_call_exp: float = 0.0
## 생사의 고비: 체력이 이 비율 아래로 내려갔고, 그 웨이브에서 잃은 체력이 close_call_loss 이상
@export var close_call_below: float = 0.0
@export var close_call_loss: float = 1.0

@export_group("잠재력")
## 새 병사의 잠재력이 1 이상, 2 이상, ...일 확률
@export var potential_chances: Array[float] = []
## 잠재력 0, 1, 2, ...일 때 많이 오를 확률. 잠재력이 더 높으면 마지막 값을 쓴다
@export var big_chance: Array[float] = [0.0]
## 적게 오를 때와 많이 오를 때의 점수 (x부터 y까지)
@export var small_points: Array[Vector2i] = [Vector2i.ONE]
@export var big_points: Array[Vector2i] = [Vector2i.ONE]
## 지금 레벨이 1보다 하나 높을 때마다 점수가 커지는 비율. 0.5 = 50%
@export var level_bonus: Array[float] = [0.0]

@export_group("오르는 양")
## 점수 1마다 오르는 양. 그 유닛의 원래 체력과 공격력에 대한 비율이다. AP가 더 높은 유닛은 AD 대신 AP가 오른다
@export var hp_per_point: float = 0.0
@export var power_per_point: float = 0.0
## 레벨마다 이 가운데 하나만 아주 조금 오른다. 앞은 StatBlock, 뒤는 SkillData의 이름
@export var small_stats: Dictionary[StringName, float] = {}
@export var small_skills: Dictionary[StringName, float] = {}

@export_group("회복")
## 하루에 차는 체력. 최대 체력의 비율
@export var daily_heal: float = 0.0


func exp_for(level: int) -> float:
	return first_exp + exp_step * (level - 1)


func roll_potential(rng: RandomNumberGenerator) -> int:
	var roll: float = rng.randf()
	return potential_chances.filter(func(chance: float) -> bool: return roll < chance).size()


## 능력치 하나가 이번 레벨에 오를 점수. level: 오르기 전의 레벨
func roll_points(potential: int, level: int, rng: RandomNumberGenerator) -> float:
	var row: int = clampi(potential, 0, big_chance.size() - 1)
	var points: Vector2i = big_points[row] if rng.randf() < big_chance[row] else small_points[row]
	return rng.randi_range(points.x, points.y) * (1.0 + level_bonus[row] * (level - 1))
