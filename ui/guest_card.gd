class_name GuestCard
extends VBoxContainer
## 여관 손님 한 명. 이름, 등급, 직업, 능력치, 잠재력과 데려오는 값을 보여준다. 그림에 마우스를 올리면 모든 능력치가 뜬다.

signal hire_pressed

const CARD_SIZE: Vector2 = Vector2(212.0, 150.0)
const FONT_SIZE: int = 16
const GRADE_NAMES: Dictionary[Combat.Grade, String] = {
	Combat.Grade.NONE: "", Combat.Grade.FINE: "고급", Combat.Grade.RARE: "희귀", Combat.Grade.HERO: "영웅", Combat.Grade.LEGEND: "전설",
}

var unit: UnitData
var hire_button: Button = Button.new()
var info: RichTextLabel = RichTextLabel.new()


## price가 0이면 공짜
func _init(guest: UnitData, price: int, can_hire: bool) -> void:
	unit = guest
	add_theme_constant_override(&"separation", 10)
	add_child(TrainingCard.new(guest, CARD_SIZE, guest.job))
	info.bbcode_enabled = true
	info.scroll_active = false
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.text = UnitInfo.styled(text_of(guest), TrainingCard.GRADE_COLORS[guest.grade], FONT_SIZE)
	info.add_theme_constant_override(&"line_separation", 4)
	info.add_theme_font_size_override(&"normal_font_size", FONT_SIZE)
	info.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(info)
	hire_button.text = "공짜로 데려오기" if price == 0 else "데려오기 금화 %d" % price
	hire_button.disabled = not can_hire
	hire_button.custom_minimum_size = Vector2(CARD_SIZE.x, 56.0)
	hire_button.add_theme_font_size_override(&"font_size", FONT_SIZE)
	hire_button.pressed.connect(hire_pressed.emit)
	add_child(hire_button)


static func text_of(guest: UnitData) -> String:
	var stats: StatBlock = guest.stats
	var lines: PackedStringArray = ["%s   잠재력 %d" % [GRADE_NAMES.get(guest.grade, ""), guest.potential], "체력 %d" % ceili(stats.max_hp)]
	lines.append("AP %s" % UnitInfo._number(stats.ap) if guest.is_mage() else "AD %s" % UnitInfo._number(stats.ad))
	lines.append("방어력 %s" % UnitInfo._number(stats.armor))
	lines.append("마법저항력 %s" % UnitInfo._number(stats.magic_resist))
	lines.append("사거리 %s" % UnitInfo._number(guest.longest_reach()))
	return "\n".join(lines)
