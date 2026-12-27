class_name CraftRules
extends Resource
## 기술자가 자라는 데 쓰는 숫자. 값은 data/craft.tres에서 바꾼다. 규칙은 docs/builders.md

## 1레벨에서 2레벨이 되는 데 필요한 경험치. 하루 일하면 1을 얻는다
@export var first_exp: float = 1.0
## 레벨이 하나 오를 때마다 필요한 경험치에 곱하는 값
@export var exp_growth: float = 1.0
## 레벨이 이만큼 오를 때마다 일이 하루씩 빨리 끝난다
@export var levels_per_day: int = 1


## 다음 레벨이 되는 데 필요한 경험치
func exp_for(level: int) -> float:
	return first_exp * pow(exp_growth, level - 1)


## 이 레벨이 days일짜리 일을 끝내는 데 걸리는 날. 아무리 빨라도 1일
func days_for(level: int, days: int) -> int:
	@warning_ignore("integer_division")
	return maxi(days - (level - 1) / levels_per_day, 1)
