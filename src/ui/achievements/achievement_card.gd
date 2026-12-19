class_name AchievementCard
extends HBoxContainer
## Shows one achievement in a row: a box with the picture of the level (or the
## achievement's own image) and the rank in front of it, with the title and the description next to it.
## Locked achievements are dimmed and show "?".

const RANK_COLORS: Dictionary[String, Color] = {
	"A": Color(1.0, 0.8, 0.45),
	"S": Color(1.0, 0.3, 0.25),
}
const DEFAULT_RANK_COLOR: Color = Color.WHITE
const LOCKED_RANK_COLOR: Color = Color(0.5, 0.47, 0.47)
const LOCKED_ROOM_MODULATE: Color = Color(0.3, 0.3, 0.3)
const LOCKED_TEXT_MODULATE: Color = Color(0.6, 0.6, 0.6)
## Hidden achievements that are still locked show only a black silhouette.
const HIDDEN_ROOM_MODULATE: Color = Color.BLACK
const HIDDEN_TITLE: String = "???"
const HIDDEN_DESCRIPTION: String = "Hidden achievement"

## Size of the room picture.
@export var room_size: Vector2 = Vector2(100, 72)
@export var rank_font_size: int = 40
## When false, the text never wraps and its length sets the width of the card.
@export var wrap_text: bool = true
## Small line shown above the title (for example "Achievement unlocked!"). Hidden when empty.
@export var header_text: String = ""

@onready var header_label: Label = $Text/Header
@onready var title_label: Label = $Text/Title
@onready var description_label: Label = $Text/Description
@onready var room: TextureRect = $RoomBox/Room
@onready var rank_label: Label = $RoomBox/RankLabel
@onready var text_box: VBoxContainer = $Text


func _ready() -> void:
	room.custom_minimum_size = room_size
	rank_label.add_theme_font_size_override("font_size", rank_font_size)
	header_label.text = header_text
	header_label.visible = not header_text.is_empty()
	if not wrap_text:
		for label: Label in [title_label, description_label]:
			label.autowrap_mode = TextServer.AUTOWRAP_OFF
			label.custom_minimum_size.x = 0.0


## Fills the card with [param achievement] (see [constant AchievementManager.ACHIEVEMENTS]).
func setup(achievement: Dictionary, unlocked: bool) -> void:
	if not is_node_ready():
		await ready

	title_label.text = achievement.get("title", "")
	description_label.text = achievement.get("description", "")
	room.texture = null
	if achievement.has("image"):
		room.texture = load(achievement["image"]) as Texture2D
	elif achievement.has("level_number"):
		room.texture = AchievementManager.get_level_preview(achievement["level_number"])

	if unlocked:
		var rank: String = achievement.get("rank", "")
		rank_label.text = rank if not rank.is_empty() else achievement.get("badge", "")
		rank_label.add_theme_color_override("font_color", RANK_COLORS.get(rank, DEFAULT_RANK_COLOR))
		room.modulate = Color.WHITE
		text_box.modulate = Color.WHITE
	else:
		rank_label.text = "?"
		rank_label.add_theme_color_override("font_color", LOCKED_RANK_COLOR)
		room.modulate = LOCKED_ROOM_MODULATE
		text_box.modulate = LOCKED_TEXT_MODULATE
		if achievement.get("hidden", false):
			title_label.text = HIDDEN_TITLE
			description_label.text = HIDDEN_DESCRIPTION
			room.modulate = HIDDEN_ROOM_MODULATE
