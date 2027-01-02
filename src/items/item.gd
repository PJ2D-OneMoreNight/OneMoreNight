@abstract class_name Item extends Node2D

const GRID_SPRITE_TEXTURE: Texture2D = preload("res://assets/items/placeholder_item_border.png")
const GRID_SHADER: Shader = preload("res://resources/shaders/item_grid.gdshader")
const DURABILITY_BAR_SCENE: PackedScene = preload("res://src/items/durability_bar.tscn")
const SFX_PITCH: Script = preload("res://src/audio/sfx_pitch.gd")

enum PlacementSurface {
	CEILING = 1,
	WALLS = 2,
	FLOOR = 4,
	BACKGROUND = 8,
}

enum PlacementState {
	PLACEABLE,
	UNPLACEABLE,
	SELECTED,
}

signal durability_changed(current_durability: int)
signal broken
@warning_ignore("unused_signal")
signal placed ## Emitted by [Map] when this item is placed on the grid.
@warning_ignore("unused_signal")
signal released ## Emitted by [Map] when this item is released from the grid.

# Should move this somewhere else
const CELL_SIZE: float = 32.0
const ALL_PLACEMENT_SURFACES: int = 15

## Matrix representing the shape of the item body with 1 and 0 ([code]Array[Array[int]][/code]). [br]
## [b]NOTE[/b]: Its more comfortable to change this in the [method Item._init] method for the new class than in the inspector
@export var grid_shape: Array = [
	[1]
]

@export_range(0, 270, 90) var rotated: int = 0
## Rotation (in degrees, clockwise) the item gets when it is spawned from an [ItemSpawner].
@export_range(0, 270, 90) var default_rotation: int = 0
@export var max_durability: int = 100
var durability: int = max_durability

@export var icon_texture: Texture2D
@export var multiplier_reduction: float = 0.0
@export var min_base_multiplier: float = 1.0
@export var max_base_multiplier: float = 3.0
var base_multiplier: float = 2.0
var multiplier: float = base_multiplier

@export_flags("Ceiling", "Walls", "Floor", "Background")
var allowed_surfaces: int = ALL_PLACEMENT_SURFACES

@export var can_rotate: bool = true

## If [code]true[/code], sprites are flipped instead of simply rotated
@export var flip_sprites: bool = false

@export var can_be_placed: bool = true
@export_multiline var description: String = "This is an item, it does something."
@export var rope_point: Vector2 ## The point in the object where the rope ends.

var grid_position: Vector2i = Vector2i.ZERO
var durability_bar: DurabilityBar
var grid_sprite: Sprite2D
var active: bool = false


func _ready() -> void:
	durability = max_durability
	if can_be_placed:
		_create_placement_outline()
		_create_durability_bar()
		_fit_placement_outline_to_grid(CELL_SIZE)
	else:
		add_to_group("props")
		deactivate()

func set_grid_shape(shape: Array) -> bool:
	if not can_be_placed:
		return false
	if not is_valid_grid_shape(shape):
		push_error("The grid shape must be a matrix of 0s and 1s.")
		return false

	grid_shape = shape.duplicate(true)
	_position_durability_bar()
	_fit_placement_outline_to_grid(CELL_SIZE)
	return true

func _create_durability_bar():
	durability_bar = DURABILITY_BAR_SCENE.instantiate()
	_position_durability_bar()
	durability_bar.hide()
	add_child(durability_bar)
	
	_update_durability_bar(false)

func _position_durability_bar() -> void:
	if durability_bar == null or grid_shape.is_empty():
		return

	var pos: Vector2 = get_grid_shape_size() * CELL_SIZE
	match rotated:
		90:
			pos.x *= 0.3
			pos.y *= 0.5
		270:
			pos.x *= 0.7
			pos.y *= 0.5
		180:
			pos.x *= 0.5
			pos.y *= 0.3
		_:
			pos.x *= 0.5
			pos.y *= 0.7
	
	durability_bar.rotation_degrees = rotated
	if rotated == 180:
		durability_bar.rotation_degrees = 0
	if rotated == 90:
		durability_bar.rotation_degrees = 270
	
	durability_bar.position = pos
	

func _create_placement_outline():
	grid_sprite = Sprite2D.new()
	grid_sprite.name = "GRID_SPRITE"
	grid_sprite.texture = GRID_SPRITE_TEXTURE
	var mat = ShaderMaterial.new()
	mat.shader = GRID_SHADER
	grid_sprite.material = mat
	grid_sprite.show_behind_parent = true
	
	add_child(grid_sprite)

func _update_durability_bar(show_bar: bool = true):
	var durability_percentage: float = (float(durability)/float(max_durability)) * 100
	
	durability_bar.update_durability(durability_percentage)
	if show_bar:
		durability_bar.keep_visible = durability_percentage == 0
		durability_bar.show()

## Sets up the outline sprite to fit the item's grid dimensions.
func _fit_placement_outline_to_grid(cell_size: float = CELL_SIZE) -> void:
	if not can_be_placed or grid_shape.is_empty() or grid_sprite == null:
		return

	var grid_pixel_size := Vector2(grid_shape[0].size(), grid_shape.size()) * cell_size

	var texture_size: Vector2 = grid_sprite.texture.get_size()
	if texture_size.x <= 0.0 or texture_size.y <= 0.0:
		return
	grid_sprite.position = grid_pixel_size * 0.5
	grid_sprite.scale = grid_pixel_size / texture_size
	
	var h := grid_shape.size()
	var w: int = grid_shape[0].size()

	var img := Image.create(w, h, false, Image.FORMAT_R8)
	for y in h:
		for x in w:
			img.set_pixel(x, y, Color(float(grid_shape[y][x]), 0.0, 0.0))

	grid_sprite.material.set_shader_parameter("grid_data", ImageTexture.create_from_image(img))
	grid_sprite.material.set_shader_parameter("grid_size", Vector2i(w, h))
	grid_sprite.material.set_shader_parameter("cell_size", CELL_SIZE)

func rotate_shape(amount: int = 90, cell_size: float = CELL_SIZE) -> void:
	set_orientation(rotated + amount, cell_size)

func lose_durability(amount: int = 1, show_bar: bool = true) -> int:
	if amount <= 0:
		return durability

	var previous_durability := durability
	durability = maxi(0, durability - amount)
	if durability != previous_durability:
		durability_changed.emit(durability)
		if durability == 0:
			modulate = Color(0.6, 0.6, 0.6, 0.8)
			broken.emit()
	
	if show_bar:
		_update_durability_bar()

	return durability

func get_rotated_grid_shape() -> Array:
	return get_grid_shape_for_rotation(rotated + 90)

func get_grid_shape_for_rotation(target_rotation: int) -> Array:
	if grid_shape.is_empty():
		return []
	var result: Array = grid_shape.duplicate(true)
	var rotation_steps: int = int(posmod(target_rotation - rotated, 360) / 90.0)
	for _step in range(rotation_steps):
		result = _rotate_shape_clockwise(result)
	return result

func set_orientation(target_rotation: int, cell_size: float = CELL_SIZE) -> void:
	if not can_be_placed or not can_rotate:
		return
	
	var normalized_rotation: int = posmod(target_rotation, 360)
	var rotation_steps: int = int(posmod(normalized_rotation - rotated, 360) / 90.0)
	for _step in range(rotation_steps):
		var previous_shape: Array = grid_shape
		grid_shape = _rotate_shape_clockwise(grid_shape)
		rotate_visual_clockwise(previous_shape, cell_size)
	rotated = normalized_rotation
	_position_durability_bar()

func _rotate_shape_clockwise(shape: Array) -> Array:
	var rotated_shape: Array = []
	var old_height: int = shape.size()
	var old_width: int = shape[0].size()
	for new_row in range(old_width):
		var row: Array = []
		for old_row in range(old_height - 1, -1, -1):
			row.append(shape[old_row][new_row])
		rotated_shape.append(row)
	return rotated_shape

func rotate_visual_clockwise(previous_shape: Array, cell_size: float = CELL_SIZE) -> void:
	var old_height: int = previous_shape.size()
	for child in get_children():
		if child is Node2D:
			child.position = Vector2(old_height * cell_size - child.position.y, child.position.x)
			child.rotation += PI * 0.5
			if flip_sprites and (child is Sprite2D or child is AnimatedSprite2D):
				_update_sprite_flip(child)

## Flips [param sprite] vertically when its rotation would leave it upside down
## (facing left at 180 degrees, or facing up at 270 degrees).
func _update_sprite_flip(sprite: Node2D) -> void:
	var degrees: int = roundi(fposmod(sprite.rotation_degrees, 360.0))
	sprite.flip_v = degrees > 90 and degrees <= 270

## Checks whether [param shape] is valid for an item body.
func is_valid_grid_shape(shape: Array) -> bool:
	if shape.is_empty():
		return false

	var column_count := -1
	for row in shape:
		if not row is Array or row.is_empty():
			return false
		if column_count == -1:
			column_count = row.size()
		elif row.size() != column_count:
			return false

		for cell in row:
			if cell != 0 and cell != 1:
				return false

	return column_count > 0

func get_grid_shape_size() -> Vector2:
	return Vector2(grid_shape[0].size(), grid_shape.size())

func set_placement_state(state: PlacementState):
	match state:
		PlacementState.PLACEABLE:
			modulate = Color(1.0, 1.0, 1.0, 0.85)
			grid_sprite.material.set_shader_parameter("line_color", Color(1.0, 1.0, 1.0))
			grid_sprite.material.set_shader_parameter("fill_color", Color(1.0, 1.0, 1.0, 0.15))
		PlacementState.UNPLACEABLE:
			modulate = Color(1.0, 0.15, 0.15, 0.85)
			grid_sprite.material.set_shader_parameter("line_color", Color(1.0, 0.15, 0.15))
			grid_sprite.material.set_shader_parameter("fill_color", Color(1.0, 0.15, 0.15, 0.15))
		PlacementState.SELECTED:
			modulate = Color(1.0, 0.8, 0.45, 1.0)
			grid_sprite.material.set_shader_parameter("line_color", Color(1.0, 0.8, 0.45))
			grid_sprite.material.set_shader_parameter("fill_color", Color(1.0, 0.8, 0.45, 0.15))

func hide_placement_outline() -> void:
	if grid_sprite != null:
		grid_sprite.hide()

func show_placement_outline() -> void:
	if grid_sprite != null:
		grid_sprite.show()

## Enables this item for normal use.
func activate() -> void:
	active = true
	if grid_sprite != null:
		grid_sprite.hide()
	_on_activate()

## Disables the normal use of this item.
func deactivate() -> void:
	active = false
	if grid_sprite != null:
		grid_sprite.show()
	_on_deactivate()

## Called when the item is to be used as a regular "sprite" (for example, by [ItemChangeButton]).
func make_sprite() -> void:
	pass

## Called when [method Item.activate] is called.
@abstract
func _on_activate() -> void;

## Called when [method Item.deactivate] is called.
@abstract
func _on_deactivate() -> void;
