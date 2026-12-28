class_name UnitInfo
extends PanelContainer
## 유닛 하나의 모든 능력치를 보여주는 창. 글을 만드는 text_of()는 배치 화면의 도움말도 함께 쓴다.

## 가릴 항목. 플레이해 보고 가리기로 한 이름을 Item에서 골라 넣으면 어디서나 빠진다
const HIDDEN: Array[Item] = []
enum Item { LEVEL, HP, ATTACK, DEFENSE, PENETRATION, SPEED, SKILLS, AURA, BODY, EQUIPMENT, STATUS }

const PHYS_NAMES: Dictionary[Combat.PhysType, String] = {
	Combat.PhysType.NONE: "물리", Combat.PhysType.SLASH: "참격", Combat.PhysType.PIERCE: "관통", Combat.PhysType.BLUNT: "타격",
}
const SCHOOL_NAMES: Dictionary[Combat.School, String] = {
	Combat.School.NONE: "마법", Combat.School.FIRE: "화염", Combat.School.ICE: "냉기", Combat.School.WATER: "물", Combat.School.LIGHTNING: "번개",
	Combat.School.EARTH: "대지", Combat.School.WIND: "바람", Combat.School.LIGHT: "빛", Combat.School.DARK: "어둠",
}

## 글자 색. 이름은 크게, 숫자는 항목마다 다른 색으로 보여준다
const TITLE_COLOR: Color = Color("ffd84d")
const WORD_COLOR: Color = Color("b9ae9c")
const NUMBER_COLORS: Dictionary[String, Color] = {
	"레벨": Color("ffd84d"), "체력": Color("8fe388"), "AD": Color("ffa866"), "AP": Color("c9a6ff"), "방어력": Color("8cc8ff"), "[": Color("ffa866"),
}

@export var label: RichTextLabel


func show_unit(unit: BattleUnit, rules: StatusRules, soldier: Soldier = null) -> void:
	label.text = styled(text_of(unit.data, unit, rules, soldier))
	# 줄이 줄어들면 창도 함께 작아지게 한다
	reset_size()
	show()


## fighter를 주면 지금 체력과 쌓인 상태도, soldier를 주면 레벨과 잠재력도 적는다.
static func text_of(unit: UnitData, fighter: BattleUnit = null, rules: StatusRules = null, soldier: Soldier = null) -> String:
	var lines: PackedStringArray = [unit.display_name + (" (정예, %s)" % unit.job if not unit.job.is_empty() and unit.is_elite else (" (정예)" if unit.is_elite else ""))]
	for item: Item in Item.values():
		if item not in HIDDEN:
			lines.append_array(_lines_of(item, unit, fighter, rules, soldier))
	return "\n".join(lines)


## text_of()의 글에 색과 크기를 입힌다. RichTextLabel에 넣는다.
static func styled(text: String, title_color: Color = TITLE_COLOR, title_size: int = 33) -> String:
	var number: RegEx = RegEx.create_from_string("([-+x]?\\d[\\d.,%]*)")
	var lines: PackedStringArray = text.split("\n")
	for i: int in lines.size():
		var line: String = lines[i].replace("[", "[lb]")
		if i == 0:
			lines[i] = "[font_size=%d][color=#%s]%s[/color][/font_size]" % [title_size, title_color.to_html(false), line]
			continue
		var color: Color = Color.WHITE
		for word: String in NUMBER_COLORS:
			if lines[i].begins_with(word):
				color = NUMBER_COLORS[word]
		lines[i] = "[color=#%s]%s[/color]" % [WORD_COLOR.to_html(false), number.sub(line, "[color=#%s]$1[/color]" % color.to_html(false), true)]
	return "\n".join(lines)


## 항목 하나에 적을 줄들. 적을 것이 없으면 비어 있다
static func _lines_of(item: Item, unit: UnitData, fighter: BattleUnit, rules: StatusRules, soldier: Soldier) -> PackedStringArray:
	var stats: StatBlock = unit.stats if unit.stats != null else StatBlock.new()
	var lines: PackedStringArray = []
	match item:
		Item.LEVEL:
			if soldier != null:
				lines.append("레벨 %d   잠재력 %d" % [soldier.level, soldier.potential])
				lines.append("경험치 %d / %d" % [floori(soldier.experience), ceili(soldier.rules.exp_for(soldier.level))])
		Item.HP:
			if fighter == null and soldier == null:
				lines.append("체력 %d" % ceili(stats.max_hp))
			else:
				lines.append("체력 %d / %d" % [ceili(fighter.hp if fighter != null else soldier.hp), ceili(stats.max_hp)])
		Item.ATTACK:
			lines.append("AD %s   AP %s" % [_number(stats.ad), _number(stats.ap)])
		Item.DEFENSE:
			lines.append("방어력 %s   마법저항력 %s" % [_number(stats.armor), _number(stats.magic_resist)])
			var guards: PackedStringArray = []
			for guard: Array in [["참격", stats.slash_guard], ["관통", stats.pierce_guard], ["타격", stats.blunt_guard]]:
				if guard[1] != 0.0:
					guards.append("%s 방어 %+d" % guard)
			if not guards.is_empty():
				lines.append("   ".join(guards))
			if unit.stats != null and unit.toughness() > 0.0:
				lines.append("받는 피해 -%d%%" % roundi(unit.toughness() * 100.0))
		Item.PENETRATION:
			lines.append("방어관통력 %s   마법관통력 %s" % [_number(stats.armor_pen), _number(stats.magic_pen)])
		Item.SPEED:
			lines.append("이동 속도 %s" % _number(stats.move_speed))
		Item.SKILLS:
			for skill: SkillData in unit.skills:
				var kind: String = PHYS_NAMES[skill.phys_type] if skill.damage_kind == Combat.DamageKind.PHYSICAL else SCHOOL_NAMES[skill.school]
				lines.append("[%s] %s x%s" % [skill.display_name, kind, _number(skill.coefficient)])
				lines.append("  %s초마다   사거리 %s" % [_number(skill.cooldown), _number(skill.attack_range)])
				var piles: PackedStringArray = _piles([skill.heat, skill.wet, skill.crack, skill.bleed, skill.shock], "%s %+d", 0.0)
				if not piles.is_empty():
					lines.append("  " + "  ".join(piles))
		Item.AURA:
			if unit.aura_power > 0.0:
				lines.append("거리 %s 안의 같은 편 피해 +%d%%" % [_number(unit.aura_radius), roundi(unit.aura_power * 100.0)])
		Item.BODY:
			if unit.body != null:
				var body: BodyMaterial = unit.body
				var rates: PackedStringArray = _piles([body.heat_rate, body.wet_rate, body.crack_rate, body.bleed_rate, body.shock_rate], "%s x%s", 1.0)
				if not rates.is_empty():
					lines.append("상태가 쌓이는 정도: " + "  ".join(rates))
		Item.EQUIPMENT:
			if not unit.items.is_empty():
				lines.append("장비: " + ", ".join(unit.items.map(func(worn: ItemData) -> String: return worn.display_name)))
		Item.STATUS:
			if fighter != null:
				lines.append("온도 %d   젖음 %d   균열 %d" % [fighter.status[Combat.Status.HEAT], fighter.status[Combat.Status.WET], fighter.status[Combat.Status.CRACK]])
				lines.append("출혈 %d / %d   충격 %d / %d" % [fighter.status[Combat.Status.BLEED], rules.bleed_limit, fighter.status[Combat.Status.SHOCK], rules.stun_limit])
	return lines


## 상태 5종의 값 가운데 usual과 다른 것만 적는다.
static func _piles(values: Array[float], form: String, usual: float) -> PackedStringArray:
	var names: Array[String] = ["온도", "젖음", "균열", "출혈", "충격"]
	var parts: PackedStringArray = []
	for i: int in values.size():
		if values[i] != usual:
			parts.append(form % [names[i], _number(values[i]) if form.ends_with("%s") else values[i]])
	return parts


## 소수점 아래가 없으면 정수로 적는다. 45.0 -> 45, 1.25 -> 1.25
static func _number(value: float) -> String:
	return String.num(value, 2).trim_suffix(".0")
