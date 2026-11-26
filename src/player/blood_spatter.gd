class_name BloodSpatter extends Sprite2D

const BLOOD_SPATTER_1 = preload("res://assets/particles/blood_spatter_1.png")
const BLOOD_SPATTER_2 = preload("res://assets/particles/blood_spatter_2.png")
const BLOOD_SPATTER_3 = preload("res://assets/particles/blood_spatter_3.png")
const BLOOD_SPATTER_4 = preload("res://assets/particles/blood_spatter_4.png")
const SKIN_CUT = preload("res://assets/player/skin_cut.png")

var textures = [
	BLOOD_SPATTER_1,
	BLOOD_SPATTER_2,
	BLOOD_SPATTER_3,
	BLOOD_SPATTER_4,
]

func randomize_pattern(small: bool = false, cut: bool = false):
	texture = get_random_texture(cut)
	self_modulate = self_modulate.darkened(randf_range(0.0, 0.3))
	rotation = randf() * PI * 2
	z_as_relative = small
	if small:
		scale *= randf_range(0.02, 0.08)
	else:
		scale *= randf_range(0.1, 0.3)

func get_random_texture(cut: bool = false) -> Texture2D:
	if cut:
		return SKIN_CUT
	return textures[randi_range(0, len(textures)-1)]
