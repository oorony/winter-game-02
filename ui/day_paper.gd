class_name DayPaper
extends PanelContainer
## 하루 보고 서류: 어제의 훈련 결과와 식량, 인구의 변화. 하루를 끝내면 한 번 뜬다. (planning.md 3번)

signal closed

const STAT_NAMES: Dictionary[StringName, String] = {
	&"max_hp": "체력", &"ad": "AD", &"ap": "AP", &"armor": "방어력", &"armor_pen": "방어관통력", &"pierce_guard": "관통 방어",
	&"attack_range": "사거리", &"bleed": "출혈 확률", &"stun": "기절 확률", &"cooldown": "공격 간격",
	&"move_speed": "이동 속도", &"magic_pen": "마법관통력", &"magic_resist": "마법저항력", &"toughness": "내구력",
}

@export var units_label: Label
@export var scroll: ScrollContainer
@export var village_label: Label
@export var close_button: Button


func _ready() -> void:
	close_button.pressed.connect(closed.emit)


## 병사는 다음 전투에서 또 자라므로 하루가 끝났을 때 바로 부른다. food와 people은 [어제, 오늘], income은 저절로 들어온 것.
func write(results: Array[TrainingGround.Result], food: Array[int], people: Array[int], income: PackedStringArray = []) -> void:
	units_label.text = "어제는 훈련한 사람이 없습니다" if results.is_empty() else "\n".join(results.map(line_of))
	village_label.text = "\n".join(PackedStringArray([_change("식량", food), _change("인구", people)]) + income)


## 일지에 남길 글. 창에 보이는 것과 같다
func text() -> String:
	var parts: PackedStringArray = [units_label.text, village_label.text]
	return "\n".join(Array(parts).filter(func(part: String) -> bool: return not part.is_empty()))


func open() -> void:
	scroll.scroll_vertical = 0
	show()


## 칸 하나에서 변한 것 모두
static func line_of(result: TrainingGround.Result) -> String:
	var soldier: Soldier = result.soldier
	if soldier == null:
		return "농부  병사까지 %d일" % result.days_left if result.days_left > 0 else "농부  훈련이 끝남. 훈련소에서 병종을 고르세요"
	if result.levels == 0:
		return "%s Lv %d  레벨업까지 %d일" % [soldier.unit.display_name, soldier.level, result.days_left]
	var parts: PackedStringArray = []
	for stat: StringName in result.gained:
		parts.append("%s %s%s" % [STAT_NAMES.get(stat, stat), "+" if result.gained[stat] > 0.0 else "", UnitInfo._number(result.gained[stat])])
	return "%s Lv %d → %d  %s" % [soldier.unit.display_name, soldier.level - result.levels, soldier.level, ", ".join(parts)]


static func _change(title: String, values: Array[int]) -> String:
	return "%s %d → %d (%+d)" % [title, values[0], values[1], values[1] - values[0]]
