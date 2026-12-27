class_name WorksiteRules
extends Resource
## 벌목장이나 광산 하나의 숫자. 값은 data/lumber_camp.tres와 data/mine.tres에서 바꾼다. 규칙은 docs/gold.md

## 광석은 쓸 곳이 생기는 버전 3에서 더한다
enum Goods { WOOD, STONE }

## 이 직업의 정예가 있어야 열린다
@export var trade: UnitData.Trade = UnitData.Trade.NONE
## 금화 1을 버는 데 필요한 일. 한 명이 하루 일하면 1이다. 12면 4명이 3일
@export var work_per_gold: int = 1
## trade 정예 한 명은 농부 몇 명 몫을 하는지
@export var expert_power: int = 1
## 한 명이 하루 일할 때 재료를 찾을 확률
@export var find_chance: float = 0.0
## 한 번 찾을 때 나오는 재료의 수
@export var find_min: int = 0
@export var find_max: int = 0
## 나오는 재료. 여럿이면 하나마다 무작위로 고른다
@export var goods: Array[Goods] = []
