extends RefCounted

const TILE_DATA: Dictionary = {
	"0": {"playable": false, "wall": false, "rotations": []},
	"tile": {"playable": true, "wall": false, "rotations": [0, 90, 180, 270]},
	"cbd": {"playable": true, "wall": true, "rotations": [270, 0]},
	"cbe": {"playable": true, "wall": true, "rotations": [0, 90]},
	"ccd": {"playable": true, "wall": true, "rotations": [180, 270]},
	"cce": {"playable": true, "wall": true, "rotations": [90, 180]},
	"pc": {"playable": true, "wall": true, "rotations": [180]},
	"pe": {"playable": true, "wall": true, "rotations": [90]},
	"pd": {"playable": true, "wall": true, "rotations": [270]},
	"pb": {"playable": true, "wall": true, "rotations": [0]}
}

static func get_data(tile_code: String) -> Dictionary:
	if not TILE_DATA.has(tile_code):
		return {}

	var tile_data: Dictionary = TILE_DATA[tile_code]
	return tile_data