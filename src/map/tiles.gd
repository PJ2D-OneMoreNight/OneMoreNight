## Class that represents a type of tile on the map. Has premade types for all tiles
class_name MapTile extends RefCounted

var playable: bool
var wall: bool
var rotations: Array[int]

func _init(
	p_playable: bool = false,
	p_wall: bool = false,
	p_rotations: Array[int] = []
) -> void:
	playable = p_playable
	wall = p_wall
	rotations = p_rotations

static var EMPTY: MapTile = MapTile.new(false, false, []) ## Empty tile

# This is not very good because its hardcoding tile positions
static var ATLAS_TILES: Dictionary = {
	Vector2i(0, 0): MapTile.new(true, true, [90, 180]),					## top left corner
	Vector2i(1, 0): MapTile.new(true, true, [180]),						## ceiling
	Vector2i(2, 0): MapTile.new(true, true, [180, 270]),				## top right corner
	Vector2i(0, 1): MapTile.new(true, true, [90]),						## left wall
	Vector2i(1, 1): MapTile.new(true, false, [0, 90, 180, 270]),		## background
	Vector2i(2, 1): MapTile.new(true, true, [270]),						## right wall
	Vector2i(0, 2): MapTile.new(true, true, [0, 90]),					## bottom left corner
	Vector2i(1, 2): MapTile.new(true, true, [0]),						## floor
	Vector2i(2, 2): MapTile.new(true, true, [270, 0]),					## bottom right corner
}

## Gets a tile based on the coordinates
static func get_tile(coords: Vector2i) -> MapTile:
	return ATLAS_TILES.get(coords, EMPTY)
