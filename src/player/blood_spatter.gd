class_name BloodSpatter extends Sprite2D

const BLOOD_SPATTER_1 = preload("res://assets/particles/blood_spatter_1.png")
const BLOOD_SPATTER_2 = preload("res://assets/particles/blood_spatter_2.png")
const BLOOD_SPATTER_3 = preload("res://assets/particles/blood_spatter_3.png")
const BLOOD_SPATTER_4 = preload("res://assets/particles/blood_spatter_4.png")

var textures = [
	BLOOD_SPATTER_1,
	BLOOD_SPATTER_2,
	BLOOD_SPATTER_3,
	BLOOD_SPATTER_4,
]

func _ready() -> void:
	randomize_pattern()

func randomize_pattern(small: bool = false):
	texture = get_random_texture()
	self_modulate = self_modulate.darkened(randf_range(0.0, 0.3))
	rotation = randf() * PI * 2
	if small:
		scale *= randf_range(0.02, 0.08)
	else:
		scale *= randf_range(0.1, 0.3)

func get_random_texture() -> Texture2D:
	return textures[randi_range(0, len(textures)-1)]
