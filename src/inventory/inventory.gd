class_name Inventory
extends TextureRect

## These buttons here don't make sense being here, but the way that inventory.tscn is structured forces this
@onready var start_button: Button = $MarginContainer/Shelves/BottomShelf/StartButton
@onready var clear_grid_button: Button = $MarginContainer/Shelves/BottomShelf/ClearGridButton
@onready var _bottom_shelf: Control = $MarginContainer/Shelves/BottomShelf
## Played when an item is turned bloodied.
@onready var bloodied_sound: AudioStreamPlayer = $BloodiedSound
## Played when an item is cleaned back to normal.
@onready var clean_sound: AudioStreamPlayer = $CleanSound

const ITEM_SPAWNER_SCENE = preload("res://src/items/item_spawner.tscn")
const BLOODIED_SWAP_BUTTON_SCRIPT: Script = preload("res://src/inventory/bloodied_swap_button.gd")
const SFX_PITCH: Script = preload("res://src/audio/sfx_pitch.gd")
const SHELF_SLOT_PATHS: Array[NodePath] = [
	^"MarginContainer/Shelves/Shelf",
	^"MarginContainer/Shelves/Shelf2",
	^"MarginContainer/Shelves/Shelf3",
	^"MarginContainer/Shelves/Shelf4",
]
## Must match the number of entries in SHELF_SLOT_PATHS.
const ITEMS_PER_INVENTORY: int = 4

@export var map: Map

## Emitted when an item on the shelf was turned into its other version (normal <-> bloodied).
signal bloodied_swapped(old_scene: PackedScene, new_scene: PackedScene)

## Seconds a bloodied / normal button stays locked after it is pressed (each shelf on its own).
@export var swap_cooldown: float = 0.4

@export_group("Bloodied Swap Animations")
## How many blood bursts (the same ones Eadgyth bleeds when hit) splash over an item turned bloodied.
@export var blood_burst_count: int = 3
@export var blood_burst_scale: float = 1.5
## Colour the item flashes when it turns bloodied, fading back to normal.
@export var blood_flash_color: Color = Color(1.0, 0.35, 0.35)
@export var blood_flash_duration: float = 0.5
## Picture scrubbed over an item cleaned back to normal.
@export var clean_texture: Texture2D
## Size of the cleaning picture, as a fraction of the shelf's height.
@export var clean_size_ratio: float = 0.9
## How many times it scrubs back and forth.
@export var clean_scrubs: int = 3
@export var clean_scrub_duration: float = 0.12
## How far it scrubs to each side, as a fraction of the shelf's width.
@export var clean_scrub_distance: float = 0.25
## How much it tilts while scrubbing, in degrees.
@export var clean_scrub_tilt: float = 15.0
@export_group("")

var _bloodied_swap_visible := false
## Shelf slots whose swap button is cooling down.
var _cooldown_slots: Array[Control] = []
## Whether the item spawners react to the player. Spawners added later follow it too.
var _spawners_enabled := true
## Whether hovering the item spawners shows their tooltip. Spawners added later follow it too.
var _tooltips_enabled := true


func _ready() -> void:
	for shelf_slot in _get_shelf_slots():
		var button := _get_swap_button(shelf_slot)
		if button != null:
			button.pressed.connect(_on_swap_button_pressed.bind(shelf_slot))
	DebugManager.debug_mode_toggled.connect(func(_enabled: bool) -> void: _refresh_swap_buttons())
	DebugManager.free_bloodied_toggled.connect(func(_enabled: bool) -> void: _refresh_swap_buttons())

func enable():
	start_button.disabled = false
	clear_grid_button.disabled = false
	set_spawners_enabled(true)

func disable():
	start_button.disabled = true
	clear_grid_button.disabled = true
	set_spawners_enabled(false)

## Turns the item spawners on or off without touching the Start / Clear Grid buttons
## (e.g. on while swapping items, when only the spawners are used).
func set_spawners_enabled(value: bool) -> void:
	_spawners_enabled = value
	for spawner in get_item_spawners():
		spawner.set_enabled(value)

## Turns the item spawners' tooltips on or off (e.g. off while swapping items).
func set_tooltips_enabled(value: bool) -> void:
	_tooltips_enabled = value
	for spawner in get_item_spawners():
		spawner.set_tooltip_enabled(value)

## Turns taking items from the shelf on or off, without changing their outline and tooltip. Only for the
## spawners that are on the shelf now.
func set_spawning_enabled(value: bool) -> void:
	for spawner in get_item_spawners():
		spawner.spawning_enabled = value

## Fills the shelves with [param item_pool]. Works without a [member map] too (e.g. before the first
## level loads); the spawners then get theirs once one is assigned to them.
func populate(item_pool: Array[PackedScene]) -> void:
	var shelf_slots := _get_shelf_slots()
	if item_pool.size() > shelf_slots.size():
		push_error("Inventory: item list cannot contain more than %d scenes." % shelf_slots.size())
		return

	var candidates: Array[PackedScene] = []
	for item_scene in item_pool:
		if item_scene == null:
			push_error("Inventory: item list contains an empty scene.")
			continue
		if not candidates.has(item_scene):
			candidates.append(item_scene)

	for index in candidates.size():
		var item_scene := candidates[index]
		var spawner := ITEM_SPAWNER_SCENE.instantiate() as ItemSpawner
		if spawner == null:
			push_error("Inventory: item spawner scene is not an ItemSpawner.")
			continue

		spawner.item_scene = item_scene
		spawner.map = map
		shelf_slots[index].add_child(spawner)
		# Keep the spawner below the swap button so the button gets the clicks.
		shelf_slots[index].move_child(spawner, 0)
		spawner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		spawner.set_enabled(_spawners_enabled)
		spawner.set_tooltip_enabled(_tooltips_enabled)
	_refresh_swap_buttons()

## Removes every spawner from the shelves so the inventory can be populated again.
func clear_item_spawners() -> void:
	for spawner in get_item_spawners():
		spawner.get_parent().remove_child(spawner)
		spawner.queue_free()

func get_item_spawners() -> Array[ItemSpawner]:
	var spawners: Array[ItemSpawner] = []
	for shelf_slot in _get_shelf_slots():
		for child in shelf_slot.get_children():
			if child is ItemSpawner:
				spawners.append(child)
	return spawners

func replace_item(old_spawner: ItemSpawner, replacement_scene: PackedScene) -> ItemSpawner:
	if old_spawner == null or not _get_shelf_slots().has(old_spawner.get_parent()):
		push_error("Inventory: item to replace is not part of this inventory.")
		return null
	if replacement_scene == null:
		push_error("Inventory: replacement item scene is empty.")
		return null

	var new_spawner := ITEM_SPAWNER_SCENE.instantiate() as ItemSpawner
	if new_spawner == null:
		push_error("Inventory: item spawner scene is not an ItemSpawner.")
		return null

	new_spawner.item_scene = replacement_scene
	new_spawner.map = map
	var shelf_slot := old_spawner.get_parent()
	var old_index := old_spawner.get_index()
	shelf_slot.remove_child(old_spawner)
	old_spawner.queue_free()
	shelf_slot.add_child(new_spawner)
	shelf_slot.move_child(new_spawner, old_index)
	new_spawner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	new_spawner.set_enabled(_spawners_enabled)
	new_spawner.set_tooltip_enabled(_tooltips_enabled)
	_refresh_swap_buttons()
	return new_spawner


## Shows or hides the buttons that turn the shelf items bloodied (or back to normal).
func set_bloodied_swap_visible(value: bool) -> void:
	_bloodied_swap_visible = value
	_refresh_swap_buttons()


## Where the shelf slots are on screen, in viewport coordinates.
func get_slot_rects() -> Array[Rect2]:
	var rects: Array[Rect2] = []
	for shelf_slot in _get_shelf_slots():
		rects.append(TutorialCoach.get_control_rect(shelf_slot))
	return rects


## Where the multipliers of the shelf items are on screen, in viewport coordinates.
func get_multiplier_rects() -> Array[Rect2]:
	var rects: Array[Rect2] = []
	for spawner in get_item_spawners():
		rects.append(TutorialCoach.get_control_rect(spawner.multiplier_container))
	return rects


## Where the buttons that can turn an item bloodied right now are on screen, in viewport coordinates.
func get_buyable_bloodied_rects() -> Array[Rect2]:
	var rects: Array[Rect2] = []
	for shelf_slot in _get_shelf_slots():
		var button := _get_swap_button(shelf_slot)
		var spawner := _get_slot_spawner(shelf_slot)
		if button == null or spawner == null or not button.visible or button.disabled:
			continue
		if not ItemsManager.is_bloodied(spawner.item_scene):
			rects.append(TutorialCoach.get_control_rect(button))
	return rects


func _refresh_swap_buttons() -> void:
	for shelf_slot in _get_shelf_slots():
		var button := _get_swap_button(shelf_slot)
		if button == null:
			continue
		var spawner := _get_slot_spawner(shelf_slot)
		if _bloodied_swap_visible and spawner != null:
			button.call(&"refresh", spawner.item_scene, _cooldown_slots.has(shelf_slot))
		else:
			button.hide()


func _on_swap_button_pressed(shelf_slot: Control) -> void:
	var spawner := _get_slot_spawner(shelf_slot)
	if spawner == null or _cooldown_slots.has(shelf_slot):
		return
	var index := get_item_spawners().find(spawner)
	var old_scene := spawner.item_scene
	var new_scene := ItemsManager.toggle_bloodied(index)
	if new_scene == null:
		return
	var new_spawner := replace_item(spawner, new_scene)
	new_spawner.disabled = spawner.disabled
	if ItemsManager.is_bloodied(new_scene):
		_play_blood_animation(shelf_slot, new_spawner)
	else:
		_play_clean_animation(shelf_slot, new_spawner)
	bloodied_swapped.emit(old_scene, new_scene)
	_start_swap_cooldown(shelf_slot)


## Locks the bloodied / normal button of [param shelf_slot] for [member swap_cooldown] seconds.
func _start_swap_cooldown(shelf_slot: Control) -> void:
	if swap_cooldown <= 0.0:
		return
	_cooldown_slots.append(shelf_slot)
	_refresh_swap_buttons()
	# Real seconds, even if the game is in slow motion.
	await get_tree().create_timer(swap_cooldown, true, false, true).timeout
	_cooldown_slots.erase(shelf_slot)
	if is_inside_tree():
		_refresh_swap_buttons()


## Splashes blood over [param shelf_slot] (like when Eadgyth is hit) and flashes the item red.
func _play_blood_animation(shelf_slot: Control, spawner: ItemSpawner) -> void:
	SFX_PITCH.play_sfx(bloodied_sound)
	var rect := shelf_slot.get_global_rect()
	var spread := rect.size * 0.2
	for i in blood_burst_count:
		var particle: GPUParticles2D = BloodManager.spawn_hit_blood_particle()
		add_child(particle)
		particle.global_position = rect.get_center() + Vector2(
			randf_range(-spread.x, spread.x), randf_range(-spread.y, spread.y)
		)
		particle.scale = Vector2.ONE * blood_burst_scale
		particle.emitting = true

	spawner.modulate = blood_flash_color
	create_tween().tween_property(spawner, "modulate", Color.WHITE, blood_flash_duration)


## Scrubs a big [member clean_texture] back and forth over [param shelf_slot] while the item clears up.
func _play_clean_animation(shelf_slot: Control, spawner: ItemSpawner) -> void:
	SFX_PITCH.play_sfx(clean_sound)
	if clean_texture == null:
		return
	var rect := shelf_slot.get_global_rect()
	var side := rect.size.y * clean_size_ratio
	var cleaner := TextureRect.new()
	cleaner.texture = clean_texture
	cleaner.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cleaner.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	cleaner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cleaner.size = Vector2(side, side)
	cleaner.pivot_offset = cleaner.size * 0.5
	cleaner.modulate = Color.TRANSPARENT
	add_child(cleaner)
	var center_x := rect.get_center().x - side * 0.5
	cleaner.global_position = rect.get_center() - cleaner.size * 0.5
	var distance := rect.size.x * clean_scrub_distance
	var tilt := deg_to_rad(clean_scrub_tilt)
	var scrub_time := clean_scrub_duration * (clean_scrubs * 2 + 1)

	spawner.modulate = Color(0.6, 0.55, 0.55)
	create_tween().tween_property(spawner, "modulate", Color.WHITE, scrub_time + 0.1)

	var tween := create_tween()
	tween.tween_property(cleaner, "modulate", Color.WHITE, 0.1)
	for i in clean_scrubs:
		tween.tween_property(cleaner, "global_position:x", center_x + distance, clean_scrub_duration).set_trans(Tween.TRANS_SINE)
		tween.parallel().tween_property(cleaner, "rotation", tilt, clean_scrub_duration)
		tween.tween_property(cleaner, "global_position:x", center_x - distance, clean_scrub_duration).set_trans(Tween.TRANS_SINE)
		tween.parallel().tween_property(cleaner, "rotation", -tilt, clean_scrub_duration)
	tween.tween_property(cleaner, "global_position:x", center_x, clean_scrub_duration).set_trans(Tween.TRANS_SINE)
	tween.parallel().tween_property(cleaner, "rotation", 0.0, clean_scrub_duration)
	tween.tween_property(cleaner, "modulate", Color.TRANSPARENT, 0.2)
	tween.parallel().tween_property(cleaner, "scale", Vector2.ONE * 1.2, 0.2)
	tween.tween_callback(cleaner.queue_free)


## The [BloodiedSwapButton] of [param shelf_slot], or null.
func _get_swap_button(shelf_slot: Control) -> Button:
	for child in shelf_slot.get_children():
		if child.get_script() == BLOODIED_SWAP_BUTTON_SCRIPT:
			return child
	return null


func _get_slot_spawner(shelf_slot: Control) -> ItemSpawner:
	for child in shelf_slot.get_children():
		if child is ItemSpawner and not child.is_queued_for_deletion():
			return child
	return null

## Returns the ItemSpawner currently hovered by the mouse, or null if none.
func get_hovered_spawner() -> ItemSpawner:
	for spawner in get_item_spawners():
		if spawner.get_global_rect().has_point(get_global_mouse_position()):
			return spawner
	return null


## Shows the bottom shelf (Start / Clear Grid buttons).
func show_bottom_shelf() -> void:
	_bottom_shelf.show()


## Hides the bottom shelf (Start / Clear Grid buttons).
func hide_bottom_shelf() -> void:
	_bottom_shelf.hide()


func _get_shelf_slots() -> Array[Control]:
	var shelf_slots: Array[Control] = []
	for shelf_path in SHELF_SLOT_PATHS:
		var shelf_slot := get_node_or_null(shelf_path) as Control
		if shelf_slot == null:
			push_error("Inventory: shelf slot is missing: %s" % shelf_path)
			continue
		shelf_slots.append(shelf_slot)
	return shelf_slots
