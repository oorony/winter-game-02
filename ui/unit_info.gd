class_name UnitInfo
extends PanelContainer
## 유닛 하나의 모든 능력치를 보여주는 창. 글을 만드는 text_of()는 배치 화면의 도움말도 함께 쓴다.

## 가릴 항목. 플레이해 보고 가리기로 한 이름을 Item에서 골라 넣으면 어디서나 빠진다
const HIDDEN: Array[Item] = []
enum Item { LEVEL, HP, MANA, ATTACK, DEFENSE, PENETRATION, SPEED, BLOCK, PLACE, SKILLS, AURA, BODY, EQUIPMENT, STATUS }

const PHYS_NAMES: Dictionary[Combat.PhysType, String] = {
	Combat.PhysType.NONE: "물리", Combat.PhysType.SLASH: "참격", Combat.PhysType.PIERCE: "관통", Combat.PhysType.BLUNT: "타격",
}
const SCHOOL_NAMES: Dictionary[Combat.School, String] = {
	Combat.School.NONE: "마법", Combat.School.FIRE: "화염", Combat.School.ICE: "냉기", Combat.School.WATER: "물", Combat.School.LIGHTNING: "번개",
	Combat.School.EARTH: "대지", Combat.School.WIND: "바람", Combat.School.LIGHT: "빛", Combat.School.DARK: "어둠",
}

const PLACE_NAMES: Dictionary[Combat.Place, String] = {
	Combat.Place.GROUND: "지상", Combat.Place.WALL: "성벽 위", Combat.Place.AIR: "공중", Combat.Place.BUILDING: "건물",
}
const PLACE_ICONS: Dictionary[Combat.Place, Texture2D] = {
	Combat.Place.GROUND: preload("res://ui/icons/place_ground.svg"), Combat.Place.WALL: preload("res://ui/icons/place_wall.svg"),
	Combat.Place.AIR: preload("res://ui/icons/place_air.svg"), Combat.Place.BUILDING: preload("res://ui/icons/place_building.svg"),
}
## 곳을 적는 줄의 앞말. 이 줄에만 아이콘을 넣는다
const IS_AT: String = "있는 곳: "
const HITS: String = "때리는 곳: "
const HITS_FROM_WALL: String = "성벽 위에 서면: "

## 글자 색. 이름은 크게, 숫자는 항목마다 다른 색으로 보여준다
const TITLE_COLOR: Color = Color("ffd84d")
const WORD_COLOR: Color = Color("b9ae9c")
const NUMBER_COLORS: Dictionary[String, Color] = {
	"레벨": Color("ffd84d"), "체력": Color("8fe388"), "마나": Color("6fc3ff"), "AD": Color("ffa866"), "AP": Color("c9a6ff"), "방어력": Color("8cc8ff"), "[": Color("ffa866"),
}

@export var label: RichTextLabel


## note: 이름 바로 아래에 적을 말
func show_unit(unit: BattleUnit, rules: StatusRules, soldier: Soldier = null, note: String = "") -> void:
	var text: String = text_of(unit.data, unit, rules, soldier)
	if not note.is_empty():
		text = text.insert(text.find("\n"), "\n" + note)
	label.text = styled(text)
	# 줄이 줄어들면 창도 함께 작아지게 한다
	reset_size()
	show()


## fighter를 주면 지금 체력과 쌓인 상태도, soldier를 주면 레벨과 잠재력도 적는다.
static func text_of(unit: UnitData, fighter: BattleUnit = null, rules: StatusRules = null, soldier: Soldier = null) -> String:
	var lines: PackedStringArray = [unit.display_name + (" (정예, %s)" % unit.job if not unit.job.is_empty() and unit.is_elite else (" (정예)" if unit.is_elite else ""))]
	for item: Item in Item.values():
		if item not in HIDDEN and not (fighter != null and fighter.defense != null and _means_nothing(item, unit)):
			lines.append_array(_lines_of(item, unit, fighter, rules, soldier))
	return "\n".join(lines)


## 방어시설에는 뜻이 없는 항목인지. 움직이지 않고 상태도 걸리지 않으며, 쏠 기술이 없으면 공격력도 없다
static func _means_nothing(item: Item, unit: UnitData) -> bool:
	return item in [Item.SPEED, Item.BODY, Item.STATUS] or (unit.skills.is_empty() and item in [Item.ATTACK, Item.PENETRATION, Item.PLACE])


## text_of()의 글에 색과 크기를 입힌다. RichTextLabel에 넣는다.
static func styled(text: String, title_color: Color = TITLE_COLOR, title_size: int = 32) -> String:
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
		for head: String in [IS_AT, HITS, HITS_FROM_WALL]:
			if line.begins_with(head):
				lines[i] = lines[i].replace(head + line.trim_prefix(head), head + _with_icons(line.trim_prefix(head)))
	return "\n".join(lines)


## 고른 항목의 줄만 적는다. 이름 줄은 없다
static func plain_part(items: Array[Item], unit: UnitData, soldier: Soldier = null) -> PackedStringArray:
	var lines: PackedStringArray = []
	for item: Item in items:
		if item not in HIDDEN:
			lines.append_array(_lines_of(item, unit, null, null, soldier))
	return lines


static func _with_icons(places: String) -> String:
	for place: Combat.Place in PLACE_NAMES:
		places = places.replace(PLACE_NAMES[place], "[img=26]%s[/img] %s" % [PLACE_ICONS[place].resource_path, PLACE_NAMES[place]])
	return places


## 고른 곳들의 이름. places는 Combat.Place를 더한 값
static func _place_names(places: int) -> String:
	return "  ".join(PLACE_NAMES.keys().filter(func(place: Combat.Place) -> bool: return places & place != 0).map(func(place: Combat.Place) -> String: return PLACE_NAMES[place]))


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
		Item.MANA:
			if unit.mana_skill != null:
				lines.append("마나 %s%d" % ["" if fighter == null else "%d / " % floori(fighter.mana), ceili(unit.mana_max)])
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
		Item.BLOCK:
			if unit.block > 0:
				lines.append("막을 수 있는 수 %d" % unit.block if fighter == null else "막는 중 %d / %d" % [fighter.blocking, unit.block])
			elif unit.block_cost > 1:
				lines.append("막으려면 %d 필요" % unit.block_cost)
		Item.PLACE:
			var place: Combat.Place = fighter.place if fighter != null else unit.place
			# 싸우기 전에는 거의 모두 지상이라, 나는 유닛만 적는다
			if fighter != null or place == Combat.Place.AIR:
				lines.append(IS_AT + _place_names(place))
			var on_wall: bool = place == Combat.Place.WALL
			lines.append(HITS + _place_names(unit.hits_from_wall if on_wall and unit.hits_from_wall != 0 else unit.hits))
			if fighter == null and unit.hits_from_wall != 0:
				lines.append(HITS_FROM_WALL + _place_names(unit.hits_from_wall))
		Item.SKILLS:
			var skills: Array[SkillData] = unit.skills.duplicate()
			if unit.mana_skill != null:
				skills.append(unit.mana_skill)
			for skill: SkillData in skills:
				var is_mana: bool = skill == unit.mana_skill
				# 도발은 피해를 주지 않는다
				var power: String = "" if skill.taunt_time > 0.0 else " %s x%s" % [kind_of(skill), _number(skill.coefficient)]
				lines.append("[%s%s]%s%s" % ["스킬: " if is_mana else "", skill.display_name, power, " %d번" % skill.shots if skill.shots > 1 else ""])
				lines.append("  %s   사거리 %s" % ["마나가 가득 차면" if is_mana else "%s초마다" % _number(skill.cooldown), _number(skill.attack_range)])
				if not skill.description.is_empty():
					lines.append("  " + skill.description.replace("\n", "\n  "))
				var piles: PackedStringArray = effects_of(skill)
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
					lines.append("상태가 걸리는 정도: " + "  ".join(rates))
		Item.EQUIPMENT:
			if not unit.items.is_empty():
				lines.append("장비: " + ", ".join(unit.items.map(func(worn: ItemData) -> String: return worn.display_name)))
		Item.STATUS:
			if fighter != null:
				lines.append("온도 %d   젖음 %d   균열 %d" % [fighter.status[Combat.Status.HEAT], fighter.status[Combat.Status.WET], fighter.status[Combat.Status.CRACK]])
				lines.append("충격 %d / %d" % [fighter.status[Combat.Status.SHOCK], rules.stun_limit])
	return lines


## 기술의 피해 유형. 예: "참격", "화염"
static func kind_of(skill: SkillData) -> String:
	return PHYS_NAMES[skill.phys_type] if skill.damage_kind == Combat.DamageKind.PHYSICAL else SCHOOL_NAMES[skill.school]


## 기술이 거는 상태. 예: ["온도 +20", "기절 10%"]
static func effects_of(skill: SkillData) -> PackedStringArray:
	var effects: PackedStringArray = _piles([skill.heat, skill.wet, skill.crack, 0.0, skill.shock], "%s %+d", 0.0)
	if skill.bleed > 0.0:
		effects.append("출혈 %s%%" % _number(skill.bleed))
	if skill.stun > 0.0:
		effects.append("기절 %s%%" % _number(skill.stun))
	return effects


## 병력 명부의 칸에 적을 능력치. _lines_of()와 달리 0인 항목도 있어서, 장비를 껴도 칸의 수가 그대로다. 가리기로 한 항목은 여기서도 빠진다
static func stat_values(unit: UnitData) -> Dictionary[String, String]:
	var stats: StatBlock = unit.stats
	var tough: int = roundi(unit.toughness() * 100.0)
	var values: Dictionary[String, String] = {}
	var groups: Dictionary[Item, Dictionary] = {
		Item.ATTACK: {"AD": _number(stats.ad), "AP": _number(stats.ap)},
		Item.PENETRATION: {"방어관통력": _number(stats.armor_pen), "마법관통력": _number(stats.magic_pen)},
		Item.SPEED: {"이동 속도": _number(stats.move_speed)},
		Item.BLOCK: {"막을 수 있는 수": str(unit.block)},
		Item.DEFENSE: {"방어력": _number(stats.armor), "마법저항력": _number(stats.magic_resist), "받는 피해": "-%d%%" % tough if tough > 0 else "0",
			"참격 방어": _signed(stats.slash_guard), "관통 방어": _signed(stats.pierce_guard), "타격 방어": _signed(stats.blunt_guard)},
	}
	for item: Item in groups:
		if item not in HIDDEN:
			values.merge(groups[item])
	return values


static func _signed(value: float) -> String:
	return "%+d" % value if value != 0.0 else "0"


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
