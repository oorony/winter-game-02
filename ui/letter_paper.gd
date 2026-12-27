class_name LetterPaper
extends PanelContainer
## 이벤트 서류 한 장을 보여주고, 누른 단추를 알려준다. 읽지 않고 닫을 수는 없다.

signal answered(is_accepted: bool)

@export var title_label: Label
@export var text_label: Label
@export var yes_button: Button
@export var no_button: Button


func _ready() -> void:
	yes_button.pressed.connect(answered.emit.bind(true))
	no_button.pressed.connect(answered.emit.bind(false))


func open(letter: Letter) -> void:
	title_label.text = letter.title
	text_label.text = letter.text
	yes_button.text = letter.choices[0]
	no_button.visible = letter.choices.size() > 1
	if no_button.visible:
		no_button.text = letter.choices[1]
	show()
