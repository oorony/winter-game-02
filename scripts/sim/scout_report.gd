class_name ScoutReport
extends RefCounted
## 정찰을 다녀온 결과. 화면은 이것을 읽어 문장으로 바꾼다.

## 확실함은 틀리지 않고, 아마도는 드물게, 소문은 자주 틀린다
enum Trust { SURE, MAYBE, RUMOR }


## 알아낸 것 하나. 틀렸는지는 적어 두지 않는다. 화면이 실수로 알려주지 않게 하기 위해서다.
class Finding:
	var trust: Trust
	## 적의 유형이면 그 적. 특징이면 null
	var enemy: UnitData
	## 적의 특징. enemy가 null일 때만 쓴다
	var enemy_trait: EnemyTraits.Kind


var survivors: Array[UnitData] = []
var dead: Array[UnitData] = []
## 죽은 유닛이 끼고 있다가 돌아온 아이템. 모두 죽으면 비어 있다
var items: Array[ItemData] = []
## 정찰이면 첫 번째는 언제나 적의 유형. 모두 죽으면 비어 있다
var findings: Array[Finding] = []
var gold: int = 0
var wood: int = 0
var stone: int = 0
## 찾은 설계도. 없으면 null
var blueprint: ItemData = null


## 첩자의 자백처럼 부대를 보내지 않고 알아낸 소식은 돌아온 유닛이 없어도 소식이 있다
func is_wiped_out() -> bool:
	return survivors.is_empty() and findings.is_empty()
