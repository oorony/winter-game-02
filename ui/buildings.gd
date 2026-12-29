class_name Buildings
extends RefCounted
## 마을에 다 지은 건물. 화면은 없다. 건설소와 대장간의 사람은 Crew가, 훈련소의 교관은 TrainingGround가 센다.

enum Kind { CASTLE, TRAINING, INN, BUILDER, FORGE, LUMBER, MINE, GRAVE, HOSPITAL, LAB }

const NAMES: Dictionary[Kind, String] = {
	Kind.CASTLE: "왕의 건물", Kind.TRAINING: "훈련소", Kind.INN: "여관", Kind.BUILDER: "건설소",
	Kind.FORGE: "대장간", Kind.LUMBER: "벌목장", Kind.MINE: "광산", Kind.GRAVE: "묘지",
	Kind.HOSPITAL: "병원", Kind.LAB: "연구소",
}
## 건물에서 하는 일. 여기에 없는 건물은 아직 열리지 않았다
const WORK: Dictionary[Kind, String] = {
	Kind.TRAINING: "새 병사를 뽑고, 병사를 다시 훈련함",
	Kind.INN: "손님 가운데 정예를 데려옴",
	Kind.BUILDER: "건물을 짓고 성벽을 고침",
	Kind.FORGE: "장비를 만들어 정예에게 끼움",
	Kind.LUMBER: "농부가 금화와 나무를 벎",
	Kind.MINE: "농부가 금화와 돌을 벎",
	Kind.GRAVE: "죽은 유닛의 비석이 모여 있음",
	Kind.HOSPITAL: "다친 유닛을 눕혀 빨리 낫게 함",
	Kind.LAB: "마법사가 알아서 연구하며 자람",
}

var village: Village
## 다 지은 건물. 여기에 없으면 마을에 서 있지 않다
var built: Array[Kind] = [Kind.CASTLE, Kind.TRAINING, Kind.INN, Kind.BUILDER, Kind.GRAVE]
## 아직 지을 수 없는 건물과 그 까닭
var locked: Dictionary[Kind, String] = {}


func _init(new_village: Village) -> void:
	village = new_village


func is_built(kind: Kind) -> bool:
	return kind in built


## 다 지었고 할 일이 있어서 누를 수 있는 건물인지
func is_open(kind: Kind) -> bool:
	return is_built(kind) and kind in WORK
