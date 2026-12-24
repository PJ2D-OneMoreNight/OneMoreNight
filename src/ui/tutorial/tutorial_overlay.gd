class_name TutorialOverlay
extends Control
## Tutorial shown from the main menu: the Instructions section followed by the Items section.

signal closed

@onready var close_button: Button = $Panel/Margin/VBox/Header/CloseButton
@onready var instructions_tab: Button = $Panel/Margin/VBox/Header/InstructionsTab
@onready var items_tab: Button = $Panel/Margin/VBox/Header/ItemsTab
@onready var instructions: TutorialBook = $Panel/Margin/VBox/Sections/InstructionsTutorial
@onready var items: TutorialBook = $Panel/Margin/VBox/Sections/ItemsTutorial


func _ready() -> void:
	close_button.pressed.connect(closed.emit)
	instructions_tab.pressed.connect(_show_instructions.bind(true))
	items_tab.pressed.connect(_show_items.bind(true))
	instructions.next_past_end.connect(_show_items.bind(true))
	items.back_past_start.connect(_show_instructions.bind(false))
	items.next_past_end.connect(hide)
	_show_instructions(true)


func open() -> void:
	_show_instructions(true)
	show()


func _show_instructions(from_start: bool) -> void:
	_select_section(instructions, instructions_tab, from_start)


func _show_items(from_start: bool) -> void:
	_select_section(items, items_tab, from_start)


func _select_section(section: TutorialBook, tab: Button, from_start: bool) -> void:
	instructions.visible = section == instructions
	items.visible = section == items
	instructions_tab.button_pressed = tab == instructions_tab
	items_tab.button_pressed = tab == items_tab
	if from_start:
		section.open_at_start()
	else:
		section.open_at_end()
