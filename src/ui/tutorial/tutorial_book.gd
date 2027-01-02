class_name TutorialBook
extends Control
## A paged section of the tutorial. Subclasses fill the pages by overriding [method _build_pages].

## Emitted when "Next" is pressed on the last page.
signal next_past_end
## Emitted when "Back" is pressed on the first page.
signal back_past_start

## Label of the "Next" button on the last page. Empty means "Finish".
@export var next_section_label: String = ""
## When true, "Back" stays enabled on the first page so the overlay can go to the previous section.
@export var has_previous_section: bool = false

@onready var page_title: Label = $VBox/PageTitle
@onready var page_icon: TextureRect = $VBox/Body/PageIcon
@onready var page_content: RichTextLabel = $VBox/Body/PageContent
@onready var page_counter: Label = $VBox/Footer/PageCounter
@onready var previous_button: Button = $VBox/Footer/PreviousButton
@onready var next_button: Button = $VBox/Footer/NextButton

## Layout of the animation spritesheets in assets/tutorial (recorded gameplay clips).
const ANIMATION_COLUMNS: int = 10
const ANIMATION_ROWS: int = 6
const ANIMATION_FPS: float = 12.0

## Each page is a Dictionary with "title" (String), "text" (BBCode String) and optionally
## "icon" (Texture2D) or "animation" (path to a spritesheet, loaded when the page is shown).
var pages: Array[Dictionary] = []
var current_page: int = 0

var _animation_atlas: AtlasTexture = null
var _animation_time: float = 0.0


func _ready() -> void:
	pages = _build_pages()
	if pages.is_empty():
		push_error("TutorialBook: '%s' has no pages." % name)
	previous_button.pressed.connect(_go_to_page.bind(-1))
	next_button.pressed.connect(_go_to_page.bind(1))
	_update_page()


func _process(delta: float) -> void:
	if _animation_atlas == null or not is_visible_in_tree():
		return
	_animation_time += delta
	var frame := int(_animation_time * ANIMATION_FPS) % (ANIMATION_COLUMNS * ANIMATION_ROWS)
	var frame_size := _animation_atlas.region.size
	@warning_ignore("integer_division")
	var row := frame / ANIMATION_COLUMNS
	var column := frame % ANIMATION_COLUMNS

	_animation_atlas.region.position = Vector2(
		column * frame_size.x,
		row * frame_size.y
	)


func _build_pages() -> Array[Dictionary]:
	return []


func open_at_start() -> void:
	current_page = 0
	_update_page()


func open_at_end() -> void:
	current_page = maxi(0, pages.size() - 1)
	_update_page()


func _go_to_page(direction: int) -> void:
	if direction > 0 and current_page >= pages.size() - 1:
		next_past_end.emit()
		return
	if direction < 0 and current_page == 0:
		back_past_start.emit()
		return
	current_page = clampi(current_page + direction, 0, pages.size() - 1)
	_update_page()


func _update_page() -> void:
	if pages.is_empty():
		return
	var page: Dictionary = pages[current_page]
	page_title.text = page.get("title", "")
	page_content.text = page.get("text", "")
	var icon: Texture2D = page.get("icon", null)
	_animation_atlas = _load_animation(page.get("animation", ""))
	if _animation_atlas != null:
		icon = _animation_atlas
	page_icon.texture = icon
	page_icon.visible = icon != null
	page_counter.text = "%d / %d" % [current_page + 1, pages.size()]
	previous_button.disabled = current_page == 0 and not has_previous_section
	var is_last_page := current_page == pages.size() - 1
	if is_last_page:
		next_button.text = next_section_label if not next_section_label.is_empty() else "Finish"
	else:
		next_button.text = "Next"


func _load_animation(path: String) -> AtlasTexture:
	if path.is_empty():
		return null
	var sheet := load(path) as Texture2D
	if sheet == null:
		push_error("TutorialBook: could not load animation '%s'." % path)
		return null
	var atlas := AtlasTexture.new()
	atlas.atlas = sheet
	atlas.region = Rect2(Vector2.ZERO, Vector2(
		sheet.get_width() / float(ANIMATION_COLUMNS),
		sheet.get_height() / float(ANIMATION_ROWS)
	))
	_animation_time = 0.0
	return atlas
