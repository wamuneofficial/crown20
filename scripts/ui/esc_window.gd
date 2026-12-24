class_name EscWindow
extends CanvasLayer

signal leave_pressed

@onready var menu: CanvasLayer = $"../Menu"
@onready var continue_button: Button = $Panel/Box/ContinueButton
@onready var leave_button: Button = $Panel/Box/LeaveButton


func _ready() -> void:
	hide()
	continue_button.pressed.connect(hide)
	leave_button.pressed.connect(leave_pressed.emit)


# Клавиша Esc открывает и закрывает окно. В главном меню оно не нужно.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not menu.visible:
		visible = not visible
