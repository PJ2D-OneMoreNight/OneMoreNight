class_name TutorialOverlay
extends Control

const PAGE_COUNT: int = 8

@onready var page_title: Label = $Panel/Margin/VBox/Header/Title
@onready var page_content: Label = $Panel/Margin/VBox/PageContent
@onready var page_counter: Label = $Panel/Margin/VBox/Footer/PageCounter
@onready var close_button: Button = $Panel/Margin/VBox/Header/CloseButton
@onready var previous_button: Button = $Panel/Margin/VBox/Footer/PreviousButton
@onready var next_button: Button = $Panel/Margin/VBox/Footer/NextButton

var current_page: int = 0


func _ready() -> void:
	close_button.pressed.connect(hide)
	previous_button.pressed.connect(_go_to_page.bind(-1))
	next_button.pressed.connect(_go_to_page.bind(1))
	_update_page()


func open() -> void:
	current_page = 0
	_update_page()
	show()


func _go_to_page(direction: int) -> void:
	if direction > 0 and current_page == PAGE_COUNT - 1:
		hide()
		return
	current_page = clampi(current_page + direction, 0, PAGE_COUNT - 1)
	_update_page()


func _update_page() -> void:
	# TODO: replace with the real tutorial content for each page.
	page_title.text = "TUTORIAL %d" % (current_page + 1)
	page_content.text = ""
	page_counter.text = "%d / %d" % [current_page + 1, PAGE_COUNT]
	previous_button.disabled = current_page == 0
	next_button.text = "Finish" if current_page == PAGE_COUNT - 1 else "Next"
