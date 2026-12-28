class_name LetterPaper
extends PanelContainer
## 이벤트 서류 한 장을 보여주고, 누른 단추를 알려준다. 읽지 않고 닫을 수는 없다.

signal answered(is_accepted: bool)

@export var title_label: Label
@export var text_label: Label
## 받아들일 수 없는 까닭
@export var short_label: Label
@export var yes_button: Button
@export var no_button: Button


func _ready() -> void:
	yes_button.pressed.connect(answered.emit.bind(true))
	no_button.pressed.connect(answered.emit.bind(false))


## shortage: 모자란 것. 비어 있지 않으면 첫 단추가 꺼지고 까닭이 보인다
func open(letter: Letter, shortage: String = "") -> void:
	title_label.text = letter.title
	text_label.text = letter.text
	short_label.text = shortage
	short_label.visible = not shortage.is_empty()
	yes_button.disabled = not shortage.is_empty()
	yes_button.text = letter.choices[0]
	no_button.visible = letter.choices.size() > 1
	if no_button.visible:
		no_button.text = letter.choices[1]
	show()
