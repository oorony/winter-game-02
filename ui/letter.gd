class_name Letter
extends RefCounted
## 책상에 온 서류 한 장: 마을에 생긴 일이나 새로 열린 것. 고를 수 있는 일은 answer()를 부를 때 일어난다. 규칙은 docs/events.md

## 어떤 기록인지. 일지에서 그림과 바탕색이 달라진다
enum Kind { NEWS, SCOUT, DAY, WAVE }
## 마을의 할 일 탁자에 놓일 두루마리의 그림. 차례는 assets/art/ui/todo_*.png의 줄과 같다
enum Picture { MIGRANTS, DROUGHT, PLAGUE, HARVEST, RATS, THIEF, PEDDLER, FESTIVAL, UNREST, OPENED, RESEARCH, REPORT, STRANGER, CONFESSION, FEAR, MERCY, INNOCENT, LEFT, ACCIDENT, HELPER, SPY, ELITE, NOTE }

var title: String
var text: String
## 누를 단추. 하나면 읽기만 하고, 둘이면 첫 단추가 받아들이는 쪽이다. 셋이면 저마다 다른 일이다
var choices: PackedStringArray = ["다 읽음"]
var event: TownEvent
var kind: Kind = Kind.NEWS
var picture: Picture = Picture.OPENED
## 일지에서 한 번 봤는지. 처음 볼 때만 "새 소식"이라고 표시한다
var is_read: bool = false
## 재료 연구를 허락할지 묻는 서류인지. 허락하면 RunState가 연구를 시작한다
var asks_research: bool = false
## 연구할 재료: "뼈"나 "철"
var material: String = ""
## 축제를 열지 묻는 서류인지와 드는 금화, 식량. 열면 RunState가 값을 치른다
var asks_festival: bool = false
var gold_cost: int = 0
var food_cost: int = 0
## 눈에 띄는 이주민을 어떻게 할지 묻는 서류나, 그 결과를 알리는 서류이면 그 사람. 고른 일은 RunState가 일으킨다
var stranger: Stranger = null
## 자백한 첩자를 처형할지 추방할지 묻는 서류인지
var asks_sentence: bool = false
## 읽지 않고 하루를 끝내면 저절로 고르는 단추의 번호. -1이면 그냥 지나간다
var default_choice: int = -1
## 지난 서류에 적을 날. 예: "2웨이브 3일째"
var date: String = ""
## 이 서류가 책상에 오는 날 바뀌는 사기. 선택의 결과를 하루 뒤에 알릴 때 쓴다
var morale: float = 0.0


func _init(new_title: String, new_text: String, new_picture: Picture = Picture.OPENED) -> void:
	title = new_title
	text = new_text
	picture = new_picture


## 골라야 하는 서류인지. 고르지 않으면 책상에 남는다
func has_choice() -> bool:
	return choices.size() > 1


## 새로 열린 것을 알리는 서류
static func opened(what: String, reason: String) -> Letter:
	return Letter.new("새로 열림: %s" % what, reason)


## 대장간의 재료 연구를 허락할지 묻는 서류
static func research(what: String, days: int) -> Letter:
	var letter: Letter = Letter.new("재료 연구: %s" % what, "대장간에서 %s 연구를 해도 될까요?\n%d일 뒤에 새 장비를 만들 수 있습니다." % [what, days], Picture.RESEARCH)
	letter.choices = ["허락", "나중에"]
	letter.asks_research = true
	letter.material = what
	return letter


## 아무도 잃지 않고 막아 낸 다음 날, 축제를 열지 묻는 서류
static func festival(food: int, rules: TownEventRules) -> Letter:
	var letter: Letter = Letter.new("축제", "지난 웨이브를 한 명도 잃지 않고 막아 냈습니다. 축제를 열까요?\n금화 %d과 식량 %d을 씁니다.\n사기가 %d 오르고, 이번 웨이브 동안 인구가 늘어나는 양이 %s배가 됩니다." % [rules.festival_gold, food, roundi(rules.festival_morale), String.num(rules.festival_growth)], Picture.FESTIVAL)
	letter.choices = ["열기", "넘어가기"]
	letter.asks_festival = true
	letter.gold_cost = rules.festival_gold
	letter.food_cost = food
	return letter


## 이주민을 받은 다음 날, 눈에 띄는 한 명을 어떻게 할지 묻는 서류. 정체는 알리지 않는다
static func of_stranger(one: Stranger) -> Letter:
	var who: String = "새로 온 %d명 가운데 하나가 눈에 띕니다." % one.group if one.group > 1 else "새로 온 사람이 눈에 띕니다."
	var letter: Letter = Letter.new("새로 온 이주민", "%s\n%s고 합니다." % [who, one.words], Picture.STRANGER)
	letter.choices = ["가둠", "일을 맡김", "모른 척함"]
	letter.default_choice = Stranger.Action.IGNORE
	letter.stranger = one
	return letter


## 가둔 첩자가 자백했다. news는 알아낸 소식
static func confession(one: Stranger, news: String) -> Letter:
	var letter: Letter = Letter.new("첩자의 자백", "가둔 이주민은 적의 첩자였습니다. 심문 끝에 자백했습니다.\n%s\n이자를 어떻게 할까요?" % news, Picture.CONFESSION)
	letter.choices = ["처형", "추방"]
	letter.default_choice = Stranger.Sentence.EXILE
	letter.stranger = one
	letter.asks_sentence = true
	return letter


static func of_event(new_event: TownEvent) -> Letter:
	var letter: Letter
	match new_event.kind:
		TownEvent.Kind.MIGRANTS:
			letter = Letter.new("많은 이주민", "식량이 넉넉하다는 소문을 듣고 %d명이 찾아왔습니다.\n받으면 인구가 %d 늘어납니다." % [new_event.amount, new_event.amount], Picture.MIGRANTS)
			letter.choices = ["받기", "돌려보내기"]
		TownEvent.Kind.PLAGUE:
			letter = Letter.new("전염병", "마을에 병이 돌아 인구가 %d 줄었습니다." % new_event.amount, Picture.PLAGUE)
		TownEvent.Kind.HARVEST:
			letter = Letter.new("풍년", "날씨가 좋아 밭 하나의 풍작 단계가 1 올랐습니다.", Picture.HARVEST)
		TownEvent.Kind.RATS:
			letter = Letter.new("쥐 떼", "창고에 쥐 떼가 들어 식량이 %d 사라졌습니다." % new_event.amount, Picture.RATS)
		TownEvent.Kind.THIEF:
			letter = Letter.new("좀도둑", "밤사이 좀도둑이 들어 금화 %d개가 사라졌습니다." % new_event.amount, Picture.THIEF)
		TownEvent.Kind.PEDDLER:
			var lines: Array = new_event.peddler.offers.map(func(offer: Peddler.Offer) -> String: return "%s: 금화 %d" % [offer.label(), offer.price])
			letter = Letter.new("떠돌이 상인", "떠돌이 상인이 찾아왔습니다. 오늘만 머무릅니다.\n%s" % "\n".join(lines), Picture.PEDDLER)
		_:
			letter = Letter.new("가뭄", "비가 오지 않아 모든 밭의 풍작 단계가 2씩 내려갔습니다.", Picture.DROUGHT)
	letter.event = new_event
	return letter


## 고른 대로 마을을 바꾼다. 하루 뒤에 알게 되는 일이 있으면 그 서류를, 없으면 null을 돌려준다.
func answer(is_accepted: bool, events: TownEvents, village: Village) -> Letter:
	if event == null or not event.has_choice() or not is_accepted:
		return null
	events.apply(event, village)
	if event.morale == 0.0:
		return null
	var late: Letter = Letter.new("마을의 불만", "이주민과 다툼이 생겨 사기가 %d 떨어졌습니다." % roundi(-event.morale), Picture.UNREST)
	late.morale = event.morale
	return late
