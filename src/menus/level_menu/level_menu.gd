class_name LevelMenu extends Node2D

## Threshold (in pixels) of mouse movement needed to trigger a drag gesture for an existing item.
const DRAG_THRESHOLD: float = 8.0
const WIN_SCENE_PATH: String = "res://src/menus/win/win_menu.tscn"
const LOSE_SCENE_PATH: String = "res://src/menus/lose/lose_menu.tscn"
const MAIN_MENU_SCENE_PATH: String = "res://src/menus/main_menu/main_menu.tscn"
const PLAYER_IDLE_TIMEOUT: float = 5.0
## Seconds the level advance menu shows the first level before zooming into it. A click skips it.
const FIRST_LEVEL_ZOOM_DELAY: float = 2.0
const SFX_PITCH: Script = preload("res://src/audio/sfx_pitch.gd")

## Camera shake presets: maximum offset in pixels and duration in seconds.
const SHAKE_SMALL_STRENGTH: float = 4.0
const SHAKE_SMALL_DURATION: float = 0.2
const SHAKE_MEDIUM_STRENGTH: float = 10.0
const SHAKE_MEDIUM_DURATION: float = 0.35
const SHAKE_LARGE_STRENGTH: float = 14.0
const SHAKE_LARGE_DURATION: float = 0.4
## Blur radius (in pixels) per pixel of shake offset strength.
const SHAKE_BLUR_PER_STRENGTH: float = 0.5
## Fraction of a screen blur's duration spent fading in; the rest fades out.
const BLUR_FADE_IN_FRACTION: float = 0.2
## Fraction of the grayscale effect's intensity related to the blurring
const GRAYSCALE_BLUR_FRACTION: float = 0.4

## How the player places items on the map.
## CLASSIC: click a spawner to equip an item (multi-placement, click-to-select, etc).
## DRAG_AND_DROP: press on a spawner or placed item, drag it, release to drop it.
enum PlacementStyle { CLASSIC, DRAG_AND_DROP }

@export var sandbox_mode: bool = false
## Placement style in use. Loaded from SettingsManager and kept in sync with it.
var placement_style: PlacementStyle = PlacementStyle.CLASSIC

var map: Map
var damage_target: float
## Rank reached so far in the current round.
var current_rank: String = ""
## Rank the last completed level ended with, shown by the item swap menu.
var completed_rank: String = ""
## Snapshot of all placed items saved right before starting the run, used to restore on restart.
var pre_run_item_placements: Array[Dictionary] = []

var inventory: Inventory

@onready var options_menu: OptionsMenu = $OptionsLayer/OptionsMenu
@onready var placement_hud: PlacementHUD = $PlacementHUD
@onready var running_hud: RunningHUD = $RunningHUD
@onready var debug_ui: DebugOverlay = $DEBUG_UI
@onready var level_container: Node2D = $Level
@onready var item_audio_panner: ItemAudioPanner = $ItemAudioPanner
@onready var threshold_scream_audio: AudioStreamPlayer = $ThresholdScreamAudio
@onready var item_change_layer: CanvasLayer = $ItemChangeLayer
@onready var item_change_menu: ItemChangeMenu = $ItemChangeLayer/ItemChangeMenu
@onready var level_advance_menu: LevelAdvanceMenu = $LevelAdvanceLayer/LevelAdvanceMenu
@onready var tutorial_coach: TutorialCoach = $TutorialCoach
## True while the tutorial waits for the first trap, whose instructions depend on the controls.
var _is_teaching_placement: bool = false
@onready var camera: Camera2D = $Camera
@onready var shake_blur_layer: CanvasLayer = $ShakeBlurLayer
@onready var shake_blur_material: ShaderMaterial = $ShakeBlurLayer/ShakeBlur.material

# Camera shake state
var shake_strength: float = 0.0
var shake_duration: float = 0.0
var shake_time_left: float = 0.0

# Screen blur state (driven by camera shakes or triggered on its own)
var blur_radius: float = 0.0
var blur_duration: float = 0.0
var blur_time_left: float = 0.0

# Draging and Selection variables

var dragging_item: Item = null
var selected_item: Item = null
var equipped_scene: PackedScene = null
var equipped_spawner: ItemSpawner = null
var has_started := false
var level_completed := false
## True while the level advance menu is zooming in or out. Gameplay input is ignored.
var is_transitioning := false
## Set when a level was completed. The item swap menu opens once the next level has zoomed in.
var item_swap_pending := false
## True when the item swap menu was opened from the debug overlay.
var _debug_item_swap_active := false
var default_next_level_text: String = ""
var item_base_multipliers: Dictionary = {}
var player_idle_time: float = 0.0
var idle_timeout_in_progress: bool = false

var is_pointer_down := false
var drag_gesture_started := false
var pointer_press_position := Vector2.ZERO
var drag_preview_mouse_position := Vector2.ZERO

## True if the item being dragged was already on the grid (not spawned from inventory).
var is_dragging_placed_item := false
var drag_original_cell := Vector2i.ZERO
var drag_original_rotation := 0

signal passed_threshold

func _ready() -> void:
	placement_style = SettingsManager.get_control_method()
	SettingsManager.control_method_changed.connect(_on_control_method_changed)

	inventory = placement_hud.inventory
	item_change_menu.inventory = inventory
	default_next_level_text = running_hud.next_level_button.text
	running_hud.hide()
	placement_hud.disable()
	item_change_layer.hide()

	# Options menu callbacks
	options_menu.resumed.connect(close_options)
	options_menu.gave_up.connect(back_to_main_menu)
	options_menu.quit.connect(_show_end_screen)

	# Placement HUD callbacks
	placement_hud.cleared_grid.connect(_clear_placed_items)
	placement_hud.started.connect(_on_start)
	placement_hud.opened_options.connect(open_options)

	# Running HUD callbacks
	running_hud.next_level_pressed.connect(_on_next_level_button_pressed)
	running_hud.restart_pressed.connect(_on_restart_button_pressed)
	running_hud.opened_options.connect(open_options)
	passed_threshold.connect(running_hud.on_threshold_passed)
	if sandbox_mode:
		running_hud.next_level_button.hide()

	# Item swap callbacks
	item_change_menu.finished.connect(_on_item_change_finished)
	inventory.bloodied_swapped.connect(_on_bloodied_swapped)

	# Initialize debug overlay with self reference for inspection
	debug_ui.setup(self)
	tutorial_coach.get_settings_rects = _get_settings_rects

	if sandbox_mode:
		if _start_level():
			placement_hud.enable()
			_update_action_buttons()
		return

	# Normally already started by the intro cutscene. Does nothing in that case.
	LevelMusic.start()

	# This scene is never reloaded between levels. The level advance menu and the levels
	# take turns on screen, and the menu moves LevelManager forward after each completed level.
	is_transitioning = true
	if LevelManager.is_endless:
		# A continued run keeps the item multipliers it had when the last level was won.
		item_base_multipliers = LevelManager.item_base_multipliers.duplicate()
	# Fill the inventory now so it is not empty while the menu shows the first level. It stays
	# disabled until the level is loaded, and _start_level keeps the multipliers picked here.
	_populate_inventory(item_base_multipliers.is_empty())
	placement_hud.disable()
	if LevelManager.endless_transition_pending:
		await _play_endless_start_transition()
		return
	level_advance_menu.open()
	await level_advance_menu.wait(FIRST_LEVEL_ZOOM_DELAY)
	await _zoom_into_current_level()


## The endless run starts on the win screen, right after the last level. Plays the transition out of
## that level that the win screen interrupted: the bat flies to the next (random) level, then the
## item swap opens there, just like between any other two levels.
func _play_endless_start_transition() -> void:
	LevelManager.endless_transition_pending = false
	completed_rank = LevelManager.completed_rank
	var finished_level_index := LevelManager.current_level_index
	level_advance_menu.open_for_departure()
	await level_advance_menu.wait(FIRST_LEVEL_ZOOM_DELAY)
	if LevelManager.advance_to_next_level():
		await level_advance_menu.play_bat_transition(finished_level_index, null)
	else:
		push_error("LevelMenu: could not advance to the next level.")
	item_swap_pending = true
	level_advance_menu.show_current_level()
	await level_advance_menu.wait_for_transit_music()
	await _zoom_into_current_level()


## Sets up the level selected in LevelManager: instantiates it, resets the per-level state and
## fills the inventory. Returns false if the level could not be loaded.
func _start_level() -> bool:
	if not _load_level_instance():
		return false
	item_audio_panner.map = map

	has_started = false
	level_completed = false
	pre_run_item_placements.clear()
	player_idle_time = 0.0
	idle_timeout_in_progress = false

	# Setup target damage threshold and HUD displays
	damage_target = DamageManager.get_threshold_for_level(LevelManager.current_level_number)
	running_hud.damage_progress_bar.max_value = damage_target
	if not sandbox_mode:
		running_hud.set_restarts_remaining(
			LevelManager.MAX_RESTARTS_PER_LEVEL - LevelManager.restarts_used_this_level
		)
	running_hud.set_next_level_text("Finish" if LevelManager.is_last_level() else default_next_level_text)
	DamageManager.start_level()
	_connect_player_damage_signals()
	_on_player_took_damage(0.0)
	running_hud.hide()
	placement_hud.show()
	running_hud.set_next_level_disabled(true)

	# Multipliers are only shuffled at the very start of the game and after an item swap.
	_populate_inventory(item_base_multipliers.is_empty())
	return true


## Fills the inventory from ItemsManager and hooks up its spawners to the current map.
## [param reshuffle_multipliers] picks new base multipliers for the items, otherwise the old ones are kept.
func _populate_inventory(reshuffle_multipliers: bool) -> void:
	inventory.clear_item_spawners()
	inventory.map = map
	inventory.populate(ItemsManager.item_scenes)
	_connect_item_spawners()
	_initialize_item_base_multipliers(reshuffle_multipliers)
	_update_item_multipliers()
	_update_action_buttons()


## Removes the current level and everything tied to it. LevelMenu itself stays loaded.
func _unload_level() -> void:
	dragging_item = null
	selected_item = null
	equipped_scene = null
	_set_equipped_spawner(null)
	_clear_drag_state()
	has_started = false
	level_completed = false

	item_audio_panner.map = null
	inventory.map = null
	for child in level_container.get_children():
		level_container.remove_child(child)
		child.queue_free()
	map = null


## Zooms the level advance menu into the level that is now selected in LevelManager.
## Gameplay input stays blocked until the level is ready to be played.
func _zoom_into_current_level() -> void:
	is_transitioning = true
	await level_advance_menu.zoom_in()
	if not _start_level():
		level_advance_menu.show_current_level()
		is_transitioning = false
		return
	# Let the real level draw once underneath the zoomed preview before the menu goes away.
	await get_tree().process_frame
	level_advance_menu.close()
	if item_swap_pending:
		# Stays transitioning (no gameplay input) until the player swaps an item or skips.
		item_swap_pending = false
		_open_item_swap()
	else:
		_enable_placement()
		is_transitioning = false
		_play_placement_tutorial()


## Shows the swap menu over the freshly loaded level, with the inventory as the drop target.
func _open_item_swap() -> void:
	_debug_item_swap_active = false
	placement_hud.disable()
	# The spawners are the drop targets of the swap, so they stay on (clicking them spawns nothing
	# while transitioning). The Start / Clear Grid buttons stay off.
	inventory.set_spawners_enabled(true)
	# The tooltips only show in the level itself, not over the swap menu.
	inventory.set_tooltips_enabled(false)
	item_change_menu.open(completed_rank)
	item_change_layer.show()
	inventory.set_bloodied_swap_visible(true)
	_play_item_swap_tutorial()


## Opens the item swap menu from the debug overlay with all items available.
func open_debug_item_swap() -> void:
	if has_started or is_transitioning or level_advance_menu.visible or item_change_layer.visible:
		return
	_cancel_equipped_item()
	_deselect_item()
	_debug_item_swap_active = true
	is_transitioning = true
	placement_hud.disable()
	inventory.set_spawners_enabled(true)
	inventory.set_tooltips_enabled(false)
	item_change_menu.open_all()
	item_change_layer.show()
	inventory.set_bloodied_swap_visible(true)

func increase_damage_multipliers(val: float):
	for i in range(len(DamageManager.damage_multipliers)):
		DamageManager.damage_multipliers[i] += val
	

## The level is done: zoom it out into the advance menu, fly the bat to the next level and zoom into it
## as the transit music ends.
## The item swap follows once the next level has zoomed in.
func _complete_level() -> void:
	if is_transitioning:
		return
	is_transitioning = true
	completed_rank = current_rank
	DamageManager.pay_level_threshold(LevelManager.current_level_number)

	# Hide the UI and take a picture of the level with the player, then another one without it.
	# The card shows the first one until the player turns into a bat and flies to the next level.
	running_hud.hide()
	placement_hud.show()
	placement_hud.disable()
	map.hide_outline()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var snapshot_with_player := _capture_level_snapshot()
	for item in map.placed_items:
		if is_instance_valid(item) and item is Player:
			item.hide()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var snapshot_without_player := _capture_level_snapshot()

	var finished_level_index := LevelManager.current_level_index
	_unload_level()
	await level_advance_menu.zoom_out(snapshot_with_player)
	if LevelManager.advance_to_next_level():
		await level_advance_menu.play_bat_transition(finished_level_index, snapshot_without_player)
	else:
		push_error("LevelMenu: could not advance to the next level.")
	item_swap_pending = true
	level_advance_menu.show_current_level()
	# Zooms in as the transit music ends. A click skips ahead.
	await level_advance_menu.wait_for_transit_music()
	await _zoom_into_current_level()


## The player swapped an item or skipped: hand control back for item placement.
func _on_item_change_finished(swapped_item: bool) -> void:
	var from_debug := _debug_item_swap_active
	_debug_item_swap_active = false
	item_change_layer.hide()
	inventory.set_bloodied_swap_visible(false)
	ItemsManager.confirm_bloodied_purchases()
	inventory.set_tooltips_enabled(true)
	if swapped_item:
		if not from_debug:
			increase_damage_multipliers(0.1)
		# Rebuild the inventory so the new item is used; debug swaps keep current multipliers.
		_populate_inventory(not from_debug)
	_enable_placement()
	is_transitioning = false


## Hands the inventory to the player for the placement phase. The item spawners are only on then
## and while swapping items.
func _enable_placement() -> void:
	placement_hud.enable()
	_update_action_buttons()


## An item on the shelf was turned bloodied (or back to normal): it keeps the slot's multiplier.
func _on_bloodied_swapped(old_scene: PackedScene, new_scene: PackedScene) -> void:
	if item_base_multipliers.has(old_scene.resource_path):
		var base_mult: float = item_base_multipliers[old_scene.resource_path]
		item_base_multipliers[new_scene.resource_path] = base_mult
		var template := new_scene.instantiate() as Item
		if template != null:
			item_base_multipliers[template.get_script()] = base_mult
			template.free()
	_connect_item_spawners()
	_update_item_multipliers()


## Returns a picture of the screen area that the level occupies.
func _capture_level_snapshot() -> Texture2D:
	var image := get_viewport().get_texture().get_image()
	var pixels_per_unit := float(image.get_width()) / get_viewport_rect().size.x
	var level_rect := LevelAdvanceMenu.get_level_screen_rect(get_viewport())
	var region := Rect2i(
		Vector2i((level_rect.position * pixels_per_unit).round()),
		Vector2i((level_rect.size * pixels_per_unit).round())
	)
	region = region.intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	return ImageTexture.create_from_image(image.get_region(region))

func _exit_tree() -> void:
	SlowMotion.reset()
	# Leaving the levels (win, lose or give up) brings the menu music back. The sandbox never
	# turned the level music on, so this does nothing there.
	LevelMusic.return_to_menu_music()

## Switches placement style live (e.g. changed from the options menu mid-level).
func _on_control_method_changed(style: PlacementStyle) -> void:
	if style == placement_style:
		return
	# Drop any in-progress drag/selection so the old style's state doesn't leak into the new one.
	_cancel_equipped_item()
	_deselect_item()
	placement_style = style
	if _is_teaching_placement:
		tutorial_coach.set_text(_get_place_trap_text())

func _unhandled_input(event: InputEvent) -> void:
	# Toggle pause / options menu
	if event.is_action_pressed("ui_cancel"):
		if options_menu.visible:
			close_options()
		else:
			open_options()

func _process(delta: float) -> void:
	_update_camera_shake(delta)
	_update_screen_blur(delta)

	if get_tree().paused:
		return

	_update_map_outline_visibility()

	if map != null and is_instance_valid(dragging_item):
		_update_drag_preview(get_global_mouse_position())

func _physics_process(delta: float) -> void:
	# Idle timeout updates with physics ticks so it pauses alongside simulation
	_update_player_idle_timer(delta)

## Instantiates and attaches the level scene designated by LevelManager.
func _load_level_instance() -> bool:
	var level_scene := LevelManager.get_current_scene()
	if level_scene == null:
		return false
	var instance := level_scene.instantiate() as Node2D
	if instance == null:
		push_error("LevelMenu: current level scene root is not a Node2D.")
		return false
	level_container.add_child(instance)
	map = instance.get_node_or_null("Map") as Map
	if map == null:
		push_error("LevelMenu: current level scene does not contain a Map.")
		instance.queue_free()
		return false
	_connect_chandelier_signals(instance)
	return true

## Shakes the camera hard whenever a chandelier in the level is destroyed.
func _connect_chandelier_signals(level_instance: Node) -> void:
	for prop in get_tree().get_nodes_in_group(&"props"):
		if level_instance.is_ancestor_of(prop):
			_connect_prop_signals(prop)

## Hooks LevelMenu reactions to a prop. Called on level load and whenever a prop is re-instanced.
func _connect_prop_signals(prop: Node) -> void:
	if prop is Chandelier and not prop.broken.is_connected(shake_camera_large):
		prop.broken.connect(shake_camera_large)
	if prop is SunlightBeam and not prop.broken.is_connected(shake_camera_large):
		prop.broken.connect(shake_camera_medium)

## Connects damage signals from any Player already in the map.
func _connect_player_damage_signals() -> void:
	for item in map.placed_items:
		if item is Player:
			var callback := Callable(self, "_on_player_took_damage")
			if not item.took_damage.is_connected(callback):
				item.took_damage.connect(callback)

## Listens to item spawner clicks from the inventory.
func _connect_item_spawners() -> void:
	for spawner in inventory.get_item_spawners():
		spawner.map = map
		var callback := Callable(self, "_on_item_spawner_spawned")
		if not spawner.item_spawned.is_connected(callback):
			spawner.item_spawned.connect(callback)


## Handles an item spawned via an inventory button click.
func _on_item_spawner_spawned(item: Item, scene: PackedScene, spawner: ItemSpawner) -> void:
	if has_started or is_transitioning or level_advance_menu.visible:
		item.queue_free()
		return
	if item is Player:
		if _has_player():
			push_warning("LevelMenu: a player is already present on the map.")
			item.queue_free()
			return
		item.took_damage.connect(_on_player_took_damage)

	if placement_style == PlacementStyle.DRAG_AND_DROP:
		_drag_and_drop_spawned(item, scene)
		return

	# Clicking the same spawner while holding an unplaced item cancels it
	if equipped_spawner == spawner and dragging_item != null and not is_dragging_placed_item:
		item.queue_free()
		_cancel_equipped_item()
		return
	if dragging_item != null and is_instance_valid(dragging_item):
		_cancel_equipped_item()

	equipped_scene = scene if spawner.can_place_multiple else null
	_set_equipped_spawner(spawner)
	if item_base_multipliers.has(scene.resource_path):
		item.base_multiplier = item_base_multipliers[scene.resource_path]
	start_dragging(item)
	_update_item_multipliers()
	# A spawner click selects an item. It does not start a map drag gesture.
	is_pointer_down = false

## Drag-and-drop style: the spawned item follows the pointer while it is held down.
func _drag_and_drop_spawned(item: Item, scene: PackedScene) -> void:
	if is_instance_valid(dragging_item):
		_cancel_equipped_item()
	equipped_scene = null
	if item_base_multipliers.has(scene.resource_path):
		item.base_multiplier = item_base_multipliers[scene.resource_path]
	start_dragging(item)
	_update_item_multipliers()
	# Pointer is held on the spawner, so the drag gesture is already in progress.
	is_pointer_down = true
	drag_gesture_started = true

## Begins dragging an item (either newly spawned or picked from the map).
func start_dragging(item: Item) -> void:
	if has_started:
		return
	if dragging_item != null and is_instance_valid(dragging_item):
		if is_dragging_placed_item:
			map.place_item(dragging_item, drag_original_cell, drag_original_rotation)
		else:
			dragging_item.queue_free()

	_deselect_item()
	dragging_item = item

	# If picking an existing item off the grid, save its coordinates to revert if needed
	is_dragging_placed_item = map.placed_items.has(item)
	if is_dragging_placed_item:
		drag_original_cell = item.grid_position
		drag_original_rotation = item.rotated
		map.release_item(item)

	dragging_item.z_index = 10
	dragging_item.set_placement_state(Item.PlacementState.PLACEABLE)
	is_pointer_down = true
	drag_gesture_started = false
	pointer_press_position = get_viewport().get_mouse_position()
	_update_action_buttons()
	_update_drag_preview(get_global_mouse_position())


## Commits placement phase and starts physics simulation.
func start() -> void:
	if has_started or not _has_player():
		return
	if not _capture_pre_run_item_placements():
		return
	SlowMotion.reset()
	_update_item_multipliers()
	has_started = true
	player_idle_time = 0.0
	idle_timeout_in_progress = false
	_deselect_item()
	placement_hud.hide()
	placement_hud.disable()
	running_hud.show()
	_on_player_took_damage(0.0)
	LevelMusic.set_running(true)

	if map.hide_on_start:
		map.hide_outline()

	# Activate physics/behavior on all placed items and map props
	for item in map.placed_items:
		if is_instance_valid(item):
			item.activate()

	# Props are rebuilt and the player re-instantiated on every restart, so targets are set per run.
	var map_player := _get_map_player()
	for prop in get_tree().get_nodes_in_group("props"):
		if prop is Hunter:
			prop.player = map_player
		prop.activate()

	# Clean up any lingering dragged item
	equipped_scene = null
	_set_equipped_spawner(null)
	if dragging_item != null and is_instance_valid(dragging_item):
		if is_dragging_placed_item:
			map.place_item(dragging_item, drag_original_cell, drag_original_rotation)
		else:
			dragging_item.queue_free()
		dragging_item = null
		is_dragging_placed_item = false

	_play_run_tutorial()

func _on_start() -> void:
	start()

## Checks whether a Player item is currently placed on the map.
func _has_player() -> bool:
	if map == null:
		return false
	for item in map.placed_items:
		if is_instance_valid(item) and item is Player:
			return true
	return false

func _initialize_item_base_multipliers(reshuffle: bool = true) -> void:
	if reshuffle:
		item_base_multipliers.clear()
	if inventory != null and reshuffle:
		var shuffled_multipliers := DamageManager.damage_multipliers.duplicate()
		shuffled_multipliers.shuffle()
		var spawners := inventory.get_item_spawners()
		for i in range(spawners.size()):
			var spawner := spawners[i]
			if spawner.item_scene == null:
				continue
			var template := spawner.item_scene.instantiate() as Item
			if template == null:
				continue
			var base_mult: float = shuffled_multipliers[i] if i < shuffled_multipliers.size() else template.base_multiplier
			item_base_multipliers[spawner.item_scene.resource_path] = base_mult
			item_base_multipliers[template.get_script()] = base_mult
			template.queue_free()

	if map != null:
		for item in map.placed_items:
			if not is_instance_valid(item) or item is Player:
				continue
			var script_key: Script = item.get_script()
			var base_mult: float
			if item_base_multipliers.has(script_key):
				base_mult = item_base_multipliers[script_key]
			elif item_base_multipliers.has(item.scene_file_path):
				base_mult = item_base_multipliers[item.scene_file_path]
			else:
				base_mult = item.base_multiplier
			item.base_multiplier = base_mult

## Updates the multiplier of every placed item and inventory spawner. Without a map (before the first
## level loads) only the spawners are updated, showing their base multipliers.
func _update_item_multipliers() -> void:
	if inventory == null:
		return

	for spawner in inventory.get_item_spawners():
		if spawner.item_scene == null:
			continue
		var template := spawner.item_scene.instantiate() as Item
		if template == null:
			continue

		var scene_key := spawner.item_scene.resource_path
		var base_mult: float = item_base_multipliers.get(scene_key, template.base_multiplier)

		var items: Array[Item] = []
		var placed_items: Array[Item] = []
		if map != null:
			placed_items = map.placed_items
		for item in placed_items:
			if is_instance_valid(item) and not (item is Player):
				if item.scene_file_path == scene_key or item.get_script() == template.get_script():
					item.base_multiplier = base_mult
					items.append(item)

		var current_multiplier := maxf(
			0.5,
			base_mult - template.multiplier_reduction * maxi(0, items.size() - 1)
		)
		for placed_item in items:
			placed_item.multiplier = current_multiplier

		spawner.set_multiplier(current_multiplier)
		template.queue_free()

## Stores scenes, grid cells, and rotations of all placed items for restarting.
func _capture_pre_run_item_placements() -> bool:
	var placements: Array[Dictionary] = []
	for item in map.placed_items:
		if not is_instance_valid(item):
			continue
		if item.scene_file_path.is_empty():
			push_error("LevelMenu: item '%s' has no source scene to restore." % item.name)
			return false
		var item_scene := ResourceLoader.load(item.scene_file_path) as PackedScene
		if item_scene == null:
			push_error("LevelMenu: could not find the scene for item '%s'." % item.name)
			return false
		placements.append({
			"scene": item_scene,
			"cell": item.grid_position,
			"rotation": item.rotated,
		})
	pre_run_item_placements = placements
	return true


func _on_player_took_damage(damage: float, resets_idle_timer: bool = true) -> void:
	if has_started and resets_idle_timer:
		player_idle_time = 0.0
	var old_rank := running_hud.damage_label.text
	running_hud.set_damage(damage, damage_target)
	current_rank = DamageManager.get_rank(damage, damage_target)
	if damage > 0.0 and running_hud.damage_label.text != old_rank:
		passed_threshold.emit()
		SFX_PITCH.play_sfx(threshold_scream_audio)
		blur_screen_medium()
	if damage > 0.0 and not sandbox_mode:
		AchievementManager.report_rank(
			LevelManager.current_level_number, DamageManager.get_rank(damage, damage_target)
		)
		AchievementManager.report_total_score(DamageManager.score)
	var reached_threshold := damage >= damage_target
	level_completed = reached_threshold
	running_hud.set_next_level_disabled(not level_completed)

func _on_next_level_button_pressed() -> void:
	if not level_completed or sandbox_mode:
		return
	if LevelManager.is_last_level():
		# Saved so the run can continue as an endless run from the win screen.
		LevelManager.item_base_multipliers = item_base_multipliers.duplicate()
		LevelManager.completed_rank = current_rank
		var win_error := get_tree().change_scene_to_file(WIN_SCENE_PATH)
		if win_error != OK:
			push_error("LevelMenu: could not open the win screen (error %d)." % win_error)
			return
		return
		
	_complete_level()

func _input(event: InputEvent) -> void:
	if get_tree().paused or has_started or map == null or is_transitioning or level_advance_menu.visible:
		return
	if tutorial_coach.is_blocking(event):
		return

	if placement_style == PlacementStyle.DRAG_AND_DROP:
		_input_drag_and_drop(event)
		return

	if event.is_action_pressed("rotate_item"):
		_rotate_action()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("select_item"):
		var global_mouse := get_global_mouse_position()
		if is_instance_valid(dragging_item) and not is_pointer_down:
			# If hovering an item and clicking on another item, switch drag target
			var clicked_item := map.get_item_at(global_mouse)
			if clicked_item != null:
				_cancel_equipped_item()
				start_dragging(clicked_item)
			else:
				is_pointer_down = true
				drag_gesture_started = false
				pointer_press_position = get_viewport().get_mouse_position()
			get_viewport().set_input_as_handled()
		elif not is_instance_valid(dragging_item) and map.is_point_inside(global_mouse):
			var clicked_placed_item := map.get_item_at(global_mouse)
			if clicked_placed_item != null:
				start_dragging(clicked_placed_item)
				get_viewport().set_input_as_handled()
			else:
				_deselect_item()
	elif event.is_action_released("select_item"):
		if is_pointer_down:
			var global_mouse := get_global_mouse_position()
			if is_instance_valid(dragging_item):
				if drag_gesture_started or not is_dragging_placed_item:
					_finish_drag(global_mouse)
				elif is_dragging_placed_item:
					# Clicked without dragging: restore original position and select it
					map.place_item(dragging_item, drag_original_cell, drag_original_rotation)
					var clicked := dragging_item
					dragging_item = null
					is_dragging_placed_item = false
					_select_item(clicked)
			is_pointer_down = false
			drag_gesture_started = false
	elif event.is_action_pressed("cancel_drag"):
		if is_instance_valid(dragging_item):
			_cancel_equipped_item()
			get_viewport().set_input_as_handled()
		elif is_instance_valid(selected_item):
			_deselect_item()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and is_pointer_down:
		if not drag_gesture_started and event.position.distance_to(pointer_press_position) >= DRAG_THRESHOLD:
			drag_gesture_started = true

## Drag-and-drop style input: press picks up an item, release drops it.
## No equipping, multi-placement, or selection.
func _input_drag_and_drop(event: InputEvent) -> void:
	if event.is_action_pressed("rotate_item"):
		if is_instance_valid(dragging_item):
			_rotate_dragging_item()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("select_item"):
		if is_instance_valid(dragging_item):
			return
		var global_mouse := get_global_mouse_position()
		if not map.is_point_inside(global_mouse):
			return
		var clicked_item := map.get_item_at(global_mouse)
		if clicked_item != null:
			start_dragging(clicked_item)
			drag_gesture_started = true
			get_viewport().set_input_as_handled()
	elif event.is_action_released("select_item"):
		if is_instance_valid(dragging_item):
			_finish_drag(get_global_mouse_position())
			# Placement failed and nothing handled it: drop the item back / discard it.
			if is_instance_valid(dragging_item):
				_cancel_equipped_item()
		is_pointer_down = false
		drag_gesture_started = false
	elif event.is_action_pressed("cancel_drag"):
		if is_instance_valid(dragging_item):
			_cancel_equipped_item()
			get_viewport().set_input_as_handled()

## Displays grid border when an item is selected or actively being positioned.
func _update_map_outline_visibility() -> void:
	if map == null:
		return
	if has_started:
		map.hide_outline()
		_set_item_grid_visibility(false)
		return

	var should_show := (
		is_instance_valid(selected_item)
		or is_instance_valid(dragging_item)
	)
	if should_show:
		map.show_outline()
	else:
		map.hide_outline()
	_set_item_grid_visibility(should_show)

func _set_item_grid_visibility(show_grids: bool) -> void:
	for child in map.get_children():
		if not child is Item:
			continue
		if show_grids:
			child.show_placement_outline()
		else:
			child.hide_placement_outline()

## Checks if the player ragdoll has settled to stop the run or advance.
func _update_player_idle_timer(delta: float) -> void:
	if get_tree().paused:
		return
	running_hud.time_label.visible = false
	if not has_started or idle_timeout_in_progress:
		return

	var player := _get_running_player()
	if not is_instance_valid(player) or not player.is_idle():
		player_idle_time = 0.0
		return

	player_idle_time += delta
	running_hud.time_label.visible = player_idle_time > 0.3
	running_hud.time_label.text = "%d" % ceil(PLAYER_IDLE_TIMEOUT - player_idle_time)
	if player_idle_time >= PLAYER_IDLE_TIMEOUT:
		_handle_player_idle_timeout()

func _get_running_player() -> Player:
	if map == null:
		return null
	for item in map.placed_items:
		if item is Player and is_instance_valid(item) and item.is_active:
			return item as Player
	return null

## The player placed in the map, active or not. [method _get_running_player] misses it while it
## is still flying in as a bat.
func _get_map_player() -> Player:
	if map == null:
		return null
	for item in map.placed_items:
		if item is Player and is_instance_valid(item):
			return item as Player
	return null

func _handle_player_idle_timeout() -> void:
	idle_timeout_in_progress = true
	_stop_run_physics()
	if level_completed and not sandbox_mode:
		_on_next_level_button_pressed()
	else:
		_on_restart_button_pressed()

func _stop_run_physics() -> void:
	SlowMotion.reset()
	for item in map.placed_items:
		if is_instance_valid(item):
			item.deactivate()
	for prop in get_tree().get_nodes_in_group("props"):
		if prop is Item:
			(prop as Item).deactivate()


## Snaps dragging item to valid grid positions and updates its visual feedback state.
func _update_drag_preview(global_mouse_pos: Vector2) -> void:
	if dragging_item == null:
		return

	drag_preview_mouse_position = global_mouse_pos
	var map_local_mouse := map.to_local(global_mouse_pos)
	var shape_size := dragging_item.get_grid_shape_size()
	var item_top_left := map_local_mouse - shape_size * map.CELL_SIZE * 0.5
	var target_origin := item_top_left / map.CELL_SIZE
	var target_cell := Vector2i(roundi(target_origin.x), roundi(target_origin.y))

	var placement: Dictionary = map.find_placement_at(dragging_item, target_origin)

	if placement.is_empty():
		dragging_item.grid_position = target_cell
		dragging_item.position = Vector2(target_cell) * map.CELL_SIZE
		dragging_item.set_placement_state(Item.PlacementState.UNPLACEABLE)
		return

	var target_rotation: int = placement["rotation"]
	dragging_item.set_orientation(target_rotation, map.CELL_SIZE)
	dragging_item.grid_position = placement["cell"]
	dragging_item.position = Vector2(dragging_item.grid_position) * map.CELL_SIZE
	dragging_item.set_placement_state(Item.PlacementState.PLACEABLE)

## Commits item placement onto the map grid or restores it if invalid.
func _finish_drag(global_mouse_pos: Vector2) -> void:
	if dragging_item == null:
		return

	var dragged_item := dragging_item
	var was_placed_item := is_dragging_placed_item
	var map_local_mouse := map.to_local(global_mouse_pos)
	var shape_size := dragging_item.get_grid_shape_size()
	var item_top_left := map_local_mouse - shape_size * map.CELL_SIZE * 0.5
	var target_origin := item_top_left / map.CELL_SIZE
	var placement: Dictionary = map.find_placement_at(dragging_item, target_origin)

	if placement.is_empty():
		var invalid_target_cell := Vector2i(roundi(target_origin.x), roundi(target_origin.y))
		# Dragging an already-placed item fully off-grid deletes it
		if was_placed_item and not (dragged_item is Player) and map.is_item_fully_outside_playable_area(
			invalid_target_cell, dragged_item.grid_shape
		):
			map.remove_item(dragged_item)
			_update_item_multipliers()
			_clear_drag_state()
		elif was_placed_item:
			map.place_item(dragging_item, drag_original_cell, drag_original_rotation)
			dragging_item.set_placement_state(Item.PlacementState.PLACEABLE)
			_clear_drag_state()
		elif equipped_scene != null and map.is_point_inside(global_mouse_pos):
			_update_drag_preview(global_mouse_pos)
		else:
			_cancel_equipped_item()
		return

	var target_cell: Vector2i = placement["cell"]
	var target_rotation: int = placement["rotation"]
	if not map.place_item(dragged_item, target_cell, target_rotation):
		return
	_update_item_multipliers()

	# If multi-placement is allowed, spawn another instance immediately
	if not was_placed_item and equipped_scene != null:
		_clear_drag_state()
		_spawn_equipped_preview(target_rotation)
	else:
		_clear_drag_state()

func _select_item_at_mouse(global_mouse_pos: Vector2) -> void:
	var item := map.get_item_at(global_mouse_pos)
	_select_item(item)

func _select_item(item: Item) -> void:
	if is_instance_valid(item) and item is Player:
		item = null

	if is_instance_valid(selected_item):
		selected_item.set_placement_state(Item.PlacementState.PLACEABLE)

	selected_item = item if is_instance_valid(item) else null
	if is_instance_valid(selected_item):
		selected_item.set_placement_state(Item.PlacementState.SELECTED)

	_update_action_buttons()

func _deselect_item() -> void:
	_select_item(null)

## Spawns the next item of the equipped scene, optionally pre-rotated to [param initial_rotation].
func _spawn_equipped_preview(initial_rotation: int = 0) -> void:
	if equipped_scene == null:
		return

	var item := equipped_scene.instantiate() as Item
	if item == null:
		push_error("Level: equipped scene is not an Item type.")
		_cancel_equipped_item()
		return

	if item_base_multipliers.has(equipped_scene.resource_path):
		item.base_multiplier = item_base_multipliers[equipped_scene.resource_path]

	map.add_child(item)
	item.deactivate()
	if item.can_rotate:
		item.set_orientation(initial_rotation, map.CELL_SIZE)
	start_dragging(item)

func _clear_drag_state() -> void:
	dragging_item = null
	is_dragging_placed_item = false
	is_pointer_down = false
	drag_gesture_started = false
	if equipped_scene == null:
		_set_equipped_spawner(null)
	_update_action_buttons()

func _cancel_equipped_item() -> void:
	if dragging_item != null and is_instance_valid(dragging_item):
		if is_dragging_placed_item:
			map.place_item(dragging_item, drag_original_cell, drag_original_rotation)
		else:
			dragging_item.queue_free()
	equipped_scene = null
	_set_equipped_spawner(null)
	_clear_drag_state()

## Highlights active inventory button when an item type is equipped.
func _set_equipped_spawner(spawner: ItemSpawner) -> void:
	if is_instance_valid(equipped_spawner):
		equipped_spawner.self_modulate = Color.WHITE
	equipped_spawner = spawner
	if is_instance_valid(equipped_spawner):
		equipped_spawner.self_modulate = Color(1.0, 0.8, 0.45)

func _delete_selected_item() -> void:
	if has_started or not is_instance_valid(selected_item) or selected_item is Player:
		return
	map.remove_item(selected_item)
	selected_item = null
	_update_item_multipliers()
	_update_action_buttons()

func _clear_placed_items() -> void:
	if has_started:
		return
	_deselect_item()
	map.clear_placed_items()
	_update_item_multipliers()
	_update_action_buttons()

func _rotate_action() -> void:
	if has_started:
		return
	if is_instance_valid(dragging_item) and dragging_item.can_rotate:
		_rotate_dragging_item()
	elif is_instance_valid(selected_item) and selected_item.can_rotate:
		_rotate_selected_item()

func _rotate_dragging_item() -> void:
	if not is_instance_valid(dragging_item) or not dragging_item.can_rotate:
		return
	dragging_item.rotate_shape(90, map.CELL_SIZE)
	_update_drag_preview(drag_preview_mouse_position)

func _rotate_selected_item() -> void:
	if not is_instance_valid(selected_item) or not selected_item.can_rotate:
		return
	var next_rot := map.find_next_valid_rotation(selected_item)
	if next_rot != selected_item.rotated:
		map.release_item(selected_item)
		selected_item.set_orientation(next_rot, map.CELL_SIZE)
		map.occupy_item(selected_item)

func _update_action_buttons() -> void:
	placement_hud.clear_grid_button_disable(self.has_started)
	placement_hud.start_button_disable(self.has_started or not _has_player())

func _on_restart_button_pressed() -> void:
	if not sandbox_mode and not LevelManager.consume_level_restart():
		_show_end_screen()
		return

	if not sandbox_mode:
		running_hud.set_restarts_remaining(
			LevelManager.MAX_RESTARTS_PER_LEVEL - LevelManager.restarts_used_this_level
		)
	DamageManager.reset_current_level()
	SlowMotion.reset()
	_restore_pre_run_placement()
	_play_last_restart_tutorial()

## Reinstantiates all items back to their pre-run positions, orientations, and states.
func _restore_pre_run_placement() -> void:
	if pre_run_item_placements.is_empty():
		push_error("LevelMenu: no pre-run item placements are available to restore.")
		return

	# Reset level props to fresh scenes
	for prop in get_tree().get_nodes_in_group("props"):
		if prop is Node2D:
			_restart_prop_scene(prop as Node2D)
		else:
			push_error("LevelMenu: prop in the 'props' group is not a Node2D.")

	# Clear runtime items from the map
	for item in map.placed_items.duplicate():
		if not is_instance_valid(item):
			continue
		item.deactivate()
		map.unregister_item(item)
		if item.get_parent() == map:
			map.remove_child(item)
		item.queue_free()

	# Re-instantiate saved pre-run items
	for placement in pre_run_item_placements:
		var item_scene: PackedScene = placement["scene"]
		var item_cell: Vector2i = placement["cell"]
		var item_rotation: int = placement["rotation"]
		var item := item_scene.instantiate() as Item
		if item == null:
			push_error("LevelMenu: a saved item scene did not instantiate an Item.")
			continue
		if item_base_multipliers.has(item_scene.resource_path):
			item.base_multiplier = item_base_multipliers[item_scene.resource_path]
		map.add_child(item)
		item.set_placement_state(item.PlacementState.PLACEABLE)
		item.deactivate()
		if item is Player:
			item.took_damage.connect(_on_player_took_damage)
		if not map.place_item(item, item_cell, item_rotation):
			push_error("LevelMenu: could not restore item '%s' to its saved placement." % item.name)
			item.queue_free()

	_update_item_multipliers()
	has_started = false
	level_completed = false
	LevelMusic.set_running(false)
	dragging_item = null
	selected_item = null
	equipped_scene = null
	_set_equipped_spawner(null)
	_clear_drag_state()
	if map.hide_on_start:
		map.hide_outline()
	_on_player_took_damage(0.0)
	running_hud.hide()
	placement_hud.show()
	_enable_placement()

func _restart_prop_scene(prop: Node2D) -> void:
	var parent := prop.get_parent()
	if parent == null:
		push_error("LevelMenu: prop '%s' has no parent to restart under." % prop.name)
		return
	if prop.scene_file_path.is_empty():
		push_error("LevelMenu: prop '%s' has no source scene to restart from." % prop.name)
		return

	var prop_scene := ResourceLoader.load(prop.scene_file_path) as PackedScene
	if prop_scene == null:
		push_error("LevelMenu: could not load the scene for prop '%s'." % prop.name)
		return
	var replacement := prop_scene.instantiate() as Node2D
	if replacement == null:
		push_error("LevelMenu: scene for prop '%s' did not instantiate a Node2D." % prop.name)
		return

	var sibling_index := prop.get_index()
	replacement.name = prop.name
	replacement.transform = prop.transform
	parent.remove_child(prop)
	prop.queue_free()
	parent.add_child(replacement)
	parent.move_child(replacement, sibling_index)
	_connect_prop_signals(replacement)


func open_options():
	get_tree().paused = true
	tutorial_coach.suspended = true
	options_menu.open()

func close_options():
	if options_menu.menu_level == 0:
		get_tree().paused = tutorial_coach.is_pausing_game()
		tutorial_coach.suspended = false
	options_menu.close()

## Ends the run on the end screen. Used both when the player loses and when they quit an endless run,
## so an endless run always ends on the same screen, which saves the score (including the damage done
## in the level being played) and shows the level reached.
func _show_end_screen() -> void:
	get_tree().paused = false
	var error := get_tree().change_scene_to_file(LOSE_SCENE_PATH)
	if error != OK:
		push_error("LevelMenu: could not open the end screen (error %d)." % error)


func back_to_main_menu():
	get_tree().paused = false
	var error := get_tree().change_scene_to_file(MAIN_MENU_SCENE_PATH)
	if error != OK:
		push_error("LevelMenu: could not open the main menu (error %d)." % error)


#region Camera shake

func shake_camera_small() -> void:
	shake_camera(SHAKE_SMALL_STRENGTH, SHAKE_SMALL_DURATION)

func shake_camera_medium() -> void:
	shake_camera(SHAKE_MEDIUM_STRENGTH, SHAKE_MEDIUM_DURATION)

func shake_camera_large() -> void:
	shake_camera(SHAKE_LARGE_STRENGTH, SHAKE_LARGE_DURATION)

## Starts a camera shake, with a blur proportional to its strength.
## A weaker shake never overrides a stronger one still in progress.
func shake_camera(strength: float, duration: float) -> void:
	blur_screen(strength * SHAKE_BLUR_PER_STRENGTH, duration)
	if strength < _current_shake_strength():
		return
	shake_strength = strength
	shake_duration = duration
	shake_time_left = duration

func _current_shake_strength() -> float:
	if shake_time_left <= 0.0 or shake_duration <= 0.0:
		return 0.0
	return shake_strength * (shake_time_left / shake_duration)

func _update_camera_shake(delta: float) -> void:
	if shake_time_left <= 0.0:
		return
	shake_time_left = maxf(shake_time_left - delta, 0.0)
	var strength := _current_shake_strength()
	camera.offset = Vector2(randf_range(-strength, strength), randf_range(-strength, strength))

#endregion

#region Screen blur

## Blur-only presets, matching the blur each camera shake preset produces.
func blur_screen_small() -> void:
	blur_screen(SHAKE_SMALL_STRENGTH * SHAKE_BLUR_PER_STRENGTH, SHAKE_SMALL_DURATION)

func blur_screen_medium() -> void:
	blur_screen(SHAKE_MEDIUM_STRENGTH * SHAKE_BLUR_PER_STRENGTH, SHAKE_MEDIUM_DURATION)

func blur_screen_large() -> void:
	blur_screen(SHAKE_LARGE_STRENGTH * SHAKE_BLUR_PER_STRENGTH, SHAKE_LARGE_DURATION)

## Blurs the screen without moving the camera. The blur and a grayscale filter fade in
## together, then fade back out over the rest of `duration`.
## A weaker blur never overrides a stronger one still in progress.
func blur_screen(radius: float, duration: float) -> void:
	# While fading in, compare against the peak so a stronger blur isn't cut short.
	var current_radius := blur_radius if _is_blur_fading_in() else _current_blur_radius()
	if radius < current_radius:
		return
	blur_radius = radius
	blur_duration = duration
	blur_time_left = duration

func _is_blur_fading_in() -> bool:
	if blur_time_left <= 0.0 or blur_duration <= 0.0:
		return false
	return 1.0 - blur_time_left / blur_duration < BLUR_FADE_IN_FRACTION

## Blur strength envelope from 0 to 1: rises during the fade-in, then falls to 0.
func _current_blur_intensity() -> float:
	if blur_time_left <= 0.0 or blur_duration <= 0.0:
		return 0.0
	var progress := 1.0 - blur_time_left / blur_duration
	if progress < BLUR_FADE_IN_FRACTION:
		return progress / BLUR_FADE_IN_FRACTION
	return (1.0 - progress) / (1.0 - BLUR_FADE_IN_FRACTION)

func _current_blur_radius() -> float:
	return blur_radius * _current_blur_intensity()

func _update_screen_blur(delta: float) -> void:
	if blur_time_left <= 0.0:
		return
	blur_time_left = maxf(blur_time_left - delta, 0.0)
	var intensity := _current_blur_intensity()
	shake_blur_material.set_shader_parameter(&"blur_radius", blur_radius * intensity)
	shake_blur_material.set_shader_parameter(&"grayscale_amount", intensity * GRAYSCALE_BLUR_FRACTION)
	shake_blur_layer.visible = intensity > 0.0

#endregion

#region Tutorials

## First time playing: who Eadgyth is, how to move her, how to place the traps and what the shelf buttons do.
func _play_placement_tutorial() -> void:
	if sandbox_mode:
		return
	TutorialManager.mark_played()
	if TutorialManager.is_seen(TutorialManager.PLACEMENT):
		return
	tutorial_coach.begin()
	await _run_placement_tutorial_steps()
	tutorial_coach.end()
	TutorialManager.mark_seen(TutorialManager.PLACEMENT)


func _run_placement_tutorial_steps() -> void:
	if not await tutorial_coach.explain(
		TutorialCoach.hint("You are [b]Eadgyth[/b].")
			+ "\n\nFour hundred years in this house. Every hunter who came for me has failed, and I'm so "
			+ "bored of living forever.\n\nTonight, I'll do it myself.",
		_get_player_rects
	):
		return
	var start_cell := _get_map_player().grid_position
	if not await tutorial_coach.wait_for(
		"It's my house. I'll stand wherever I like.\n\n"
			+ TutorialCoach.hint("Drag yourself to another spot in the room."),
		_get_player_rects,
		func() -> bool: return dragging_item == null and _get_map_player().grid_position != start_cell,
		_get_room_rects
	):
		return
	if not await tutorial_coach.explain(
		"The hunters left me all these [b]traps[/b]. How thoughtful.\n\n"
			+ "They never worked in their hands. Maybe they will in mine.",
		inventory.get_slot_rects
	):
		return
	if not await tutorial_coach.explain(
		"Some will hurt me more than others.\n\n"
			+ TutorialCoach.hint(
				"This number multiplies the damage of each trap. Using the same trap again [b]lowers[/b] it, "
				+ "so mix them up."
			),
		inventory.get_multiplier_rects
	):
		return

	var inspect_hint := "Hover over the traps on your shelf to remember what they do."
	if _is_touch_device():
		inspect_hint = "Long-press the traps on your shelf to remember what they do."
	# Only to look at: a click on a trap goes on to the next step instead of taking it.
	inventory.set_spawning_enabled(false)
	var go_on := await tutorial_coach.explain(
		"What did each of these do again? My memory isn't what it was two centuries ago.\n\n"
			+ TutorialCoach.hint(inspect_hint),
		inventory.get_slot_rects,
		false,
		inventory.get_slot_rects
	)
	inventory.set_spawning_enabled(true)
	if not go_on:
		return

	_is_teaching_placement = true
	var has_placed: bool = await tutorial_coach.wait_for(
		_get_place_trap_text(),
		inventory.get_slot_rects,
		_has_placed_trap,
		_get_placement_rects
	)
	_is_teaching_placement = false
	if not has_placed:
		return
	# The classic controls keep the trap equipped, which would follow the mouse over the next steps.
	_cancel_equipped_item()
	_deselect_item()

	if not await tutorial_coach.explain(
		"Oh, this is going to hurt. I can't wait.\n\n"
			+ TutorialCoach.hint("When you're happy with your traps, press [b]Start[/b] and suffer."),
		func() -> Array[Rect2]: return [TutorialCoach.get_control_rect(inventory.start_button)]
	):
		return
	if not await tutorial_coach.explain(
		"What a mess. At my age, I refuse to tidy up by hand.\n\n"
			+ TutorialCoach.hint("Press [b]Clean[/b] to remove every trap at once."),
		func() -> Array[Rect2]: return [TutorialCoach.get_control_rect(inventory.clear_grid_button)]
	):
		return
	# Nothing in particular to look at: from here on the player is on their own.
	await tutorial_coach.explain(
		"Enough thinking. The night is short, and I have dying to do.\n\n"
			+ TutorialCoach.hint(
				"Now it's up to you. Set up your traps, press [b]Start[/b] and try to beat this room."
			),
		Callable(),
		true
	)


## First time starting a run: the ranks to aim for, and the Skip and Restart buttons.
func _play_run_tutorial() -> void:
	if sandbox_mode or TutorialManager.is_seen(TutorialManager.FIRST_START):
		return
	tutorial_coach.begin(true)
	await _run_run_tutorial_steps()
	tutorial_coach.end()
	TutorialManager.mark_seen(TutorialManager.FIRST_START)


func _run_run_tutorial_steps() -> void:
	if not await tutorial_coach.explain(
		"Here it comes. Every wound fills this cross with my pain.\n\n"
			+ TutorialCoach.hint(
				"Reach the first line for rank [b]D[/b] to clear the room. Keep suffering for [b]C[/b], "
				+ "[b]B[/b], [b]A[/b] and, at the very top, [b]S[/b]."
			),
		running_hud.get_rank_rects
	):
		return
	if not await tutorial_coach.explain(
		"Is that enough for one room? Or can I take a little more?\n\n"
			+ TutorialCoach.hint(
				"From rank [b]D[/b] on, press [b]%s[/b] to move on, or stay for a better rank."
				% running_hud.next_level_button.text
			),
		func() -> Array[Rect2]: return [TutorialCoach.get_control_rect(running_hud.next_level_button)]
	):
		return
	await tutorial_coach.explain(
		"If this doesn't hurt enough, I'll get back up, move my traps around and try again.\n\n"
			+ TutorialCoach.hint(
				"Press [b]Restart[/b] to try again. You can only do it [b]%d times[/b] in each room."
				% LevelManager.MAX_RESTARTS_PER_LEVEL
			),
		func() -> Array[Rect2]: return [TutorialCoach.get_control_rect(running_hud.restart_button)],
		true
	)


## First time using the last restart of a room: failing again ends the run.
func _play_last_restart_tutorial() -> void:
	if sandbox_mode or TutorialManager.is_seen(TutorialManager.LAST_RESTART):
		return
	if LevelManager.restarts_used_this_level < LevelManager.MAX_RESTARTS_PER_LEVEL:
		return
	tutorial_coach.begin()
	await tutorial_coach.explain(
		"I can't get back up forever. This is my last chance in this room.\n\n"
			+ TutorialCoach.hint(
				"You have [b]no restarts left[/b]. Place your traps carefully: if you don't reach rank "
				+ "[b]D[/b] this time, your night is over."
			),
		func() -> Array[Rect2]: return [TutorialCoach.get_control_rect(inventory.start_button)],
		true
	)
	tutorial_coach.end()
	TutorialManager.mark_seen(TutorialManager.LAST_RESTART)


## First time in the item swap menu, and first time a bloodied item can be bought there. Both can
## happen at once: the swap itself comes last because it closes the menu.
func _play_item_swap_tutorial() -> void:
	var show_swap := not TutorialManager.is_seen(TutorialManager.ITEM_SWAP)
	var show_bloodied := (
		not TutorialManager.is_seen(TutorialManager.BLOODIED)
		and not inventory.get_buyable_bloodied_rects().is_empty()
	)
	if not show_swap and not show_bloodied:
		return
	tutorial_coach.begin()
	await _run_item_swap_tutorial_steps(show_swap, show_bloodied)
	tutorial_coach.end()
	if show_swap:
		TutorialManager.mark_seen(TutorialManager.ITEM_SWAP)
	if show_bloodied:
		TutorialManager.mark_seen(TutorialManager.BLOODIED)


func _run_item_swap_tutorial_steps(show_swap: bool, show_bloodied: bool) -> void:
	if show_swap and not await tutorial_coach.explain(
		"Still alive. How disappointing.\n\nBut look what else the hunters left behind...\n\n"
			+ TutorialCoach.hint(
				"Swap one of your traps for one of these. Every swap makes [b]all[/b] your multipliers go "
				+ "[b]up[/b], but shuffles them between your traps."
			),
		item_change_menu.get_offer_rects
	):
		return
	if show_bloodied:
		if not await tutorial_coach.explain(
			"So much of my [b]blood[/b] on the floor. It would be a shame to waste it.\n\n"
				+ TutorialCoach.hint(
					"Press a drop to soak that trap in your blood and give it a new twist. The number is how "
					+ "many you can afford.\n\nThe more you suffer beyond a room's target, the more blood you get."
				),
			inventory.get_buyable_bloodied_rects
		):
			return
		if not await tutorial_coach.explain(
			"And if I regret it? I've had four hundred years of regrets, one more is nothing.\n\n"
				+ TutorialCoach.hint(
					"Press it again to clean the trap and get your blood back. Decide before you swap: "
					+ "after that, it's final."
				),
			inventory.get_buyable_bloodied_rects,
			not show_swap
		):
			return
	if show_swap:
		await tutorial_coach.wait_for(
			"Which one will finally do it?\n\n"
				+ TutorialCoach.hint("Drag one of these onto the trap on your shelf you want to replace."),
			item_change_menu.get_offer_rects,
			func() -> bool: return not item_change_layer.visible
		)


func _get_place_trap_text() -> String:
	var place_hint := "Click a trap, then click where you want it in the room."
	if placement_style == PlacementStyle.DRAG_AND_DROP:
		place_hint = "Drag a trap from your shelf into the room."
	return "Which one should I try first?\n\n" + TutorialCoach.hint(place_hint)


## The settings button on screen, if there is one within reach.
func _get_settings_rects() -> Array[Rect2]:
	for button: Button in [placement_hud.settings_button, running_hud.settings_button]:
		if button.is_visible_in_tree():
			return [TutorialCoach.get_control_rect(button)]
	return []


func _get_player_rects() -> Array[Rect2]:
	var player := _get_map_player()
	if player == null:
		return []
	var local_rect := Rect2(Vector2.ZERO, player.get_grid_shape_size() * Map.CELL_SIZE)
	return [player.get_global_transform_with_canvas() * local_rect]


## Everything needed to place a trap: the shelf items and the room.
func _get_placement_rects() -> Array[Rect2]:
	var rects := inventory.get_slot_rects()
	rects.append_array(_get_room_rects())
	return rects


func _get_room_rects() -> Array[Rect2]:
	return [LevelAdvanceMenu.get_level_screen_rect(get_viewport())]


func _has_placed_trap() -> bool:
	return map != null and map.placed_items.any(
		func(item: Item) -> bool: return is_instance_valid(item) and not item is Player
	)


static func _is_touch_device() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")

#endregion
