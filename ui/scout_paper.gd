class_name ScoutPaper
extends PanelContainer
## 정찰 보고 서류: 적의 소식, 얻은 것, 잃은 유닛을 문장으로 보여준다.

signal closed

const TRUST: Dictionary[ScoutReport.Trust, String] = {
	ScoutReport.Trust.SURE: "확실함", ScoutReport.Trust.MAYBE: "아마도", ScoutReport.Trust.RUMOR: "소문",
}
const TRAITS: Dictionary[EnemyTraits.Kind, String] = {
	EnemyTraits.Kind.WEAK_SLASH: "베기에 약하다",
	EnemyTraits.Kind.WEAK_PIERCE: "찌르기에 약하다",
	EnemyTraits.Kind.WEAK_BLUNT: "둔기에 약하다",
	EnemyTraits.Kind.TOUGH_SLASH: "베어도 잘 다치지 않는다",
	EnemyTraits.Kind.TOUGH_PIERCE: "찔러도 잘 다치지 않는다",
	EnemyTraits.Kind.TOUGH_BLUNT: "때려도 잘 다치지 않는다",
	EnemyTraits.Kind.ARMORED: "몸이 갑옷처럼 단단하다",
	EnemyTraits.Kind.WET: "몸이 젖어 있다",
	EnemyTraits.Kind.BRITTLE: "몸에 금이 잘 간다",
	EnemyTraits.Kind.BLOODLESS: "피를 흘리지 않는다",
	EnemyTraits.Kind.SMASHES_CROWD: "모여 있는 병사를 한꺼번에 공격한다",
	EnemyTraits.Kind.RUSHES_KEEP: "곧장 왕의 건물로 간다",
}

@export var news_label: Label
@export var result_label: Label
@export var close_button: Button


func _ready() -> void:
	close_button.pressed.connect(closed.emit)


func open(report: ScoutReport) -> void:
	news_label.text = news(report)
	result_label.text = result(report)
	show()


static func news(report: ScoutReport) -> String:
	if report.is_wiped_out():
		return "아무도 돌아오지 않았다. 적의 소식을 알 수 없다."
	var lines: PackedStringArray = []
	for finding: ScoutReport.Finding in report.findings:
		var said: String = "이번에 오는 적은 %s" % finding.enemy.display_name if finding.enemy != null else TRAITS[finding.enemy_trait]
		lines.append("[%s] %s" % [TRUST[finding.trust], said])
	return "\n".join(lines)


## 여러 보고에서 알아낸 것을 모은다. 같은 소식은 한 번만 적는다.
static func all_news(reports: Array[ScoutReport]) -> String:
	var lines: PackedStringArray = []
	for report: ScoutReport in reports:
		for line: String in news(report).split("\n"):
			if not report.is_wiped_out() and line not in lines:
				lines.append(line)
	return "\n".join(lines) if not lines.is_empty() else "이번에 오는 적을 아직 모릅니다"


static func result(report: ScoutReport) -> String:
	var lines: PackedStringArray = []
	lines.append("돌아온 유닛: %s" % _count_names(report.survivors))
	lines.append("잃은 유닛: %s" % _count_names(report.dead))
	var gains: PackedStringArray = []
	if report.gold > 0:
		gains.append("금화 %d" % report.gold)
	if report.wood > 0:
		gains.append("나무 %d" % report.wood)
	if report.stone > 0:
		gains.append("돌 %d" % report.stone)
	if report.blueprint != null:
		gains.append("%s 설계도" % report.blueprint.display_name)
	lines.append("얻은 것: %s" % ("없음" if gains.is_empty() else ", ".join(gains)))
	if not report.items.is_empty():
		var names: PackedStringArray = []
		for item: ItemData in report.items:
			names.append(item.display_name)
		lines.append("되찾은 장비: %s" % ", ".join(names))
	return "\n".join(lines)


## 예: "근접병 2, 전사 1"
static func _count_names(units: Array[UnitData]) -> String:
	var counts: Dictionary[String, int] = {}
	for unit: UnitData in units:
		counts[unit.display_name] = counts.get(unit.display_name, 0) + 1
	var parts: PackedStringArray = []
	for unit_name: String in counts:
		parts.append("%s %d" % [unit_name, counts[unit_name]])
	return "없음" if parts.is_empty() else ", ".join(parts)
