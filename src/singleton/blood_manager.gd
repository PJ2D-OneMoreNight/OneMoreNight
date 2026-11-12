extends Node

const HIT_BLOOD_PARTICLES = preload("res://src/player/hit_blood_particles.tscn")
const BLOOD_SPATTER = preload("res://src/player/blood_spatter.tscn")

const SPATTER_PREWARM := 200

var _spatter_pool: Array[Sprite2D] = []


func _ready() -> void:
	for i in SPATTER_PREWARM:
		_spatter_pool.append(_create_spatter())

func _exit_tree() -> void:
	# Pooled nodes are outside the tree, so they won't be freed automatically
	for s in _spatter_pool:
		if is_instance_valid(s):
			s.free()
	_spatter_pool.clear()

func spawn_blood_spatter() -> Sprite2D:
	var spatter: Sprite2D
	if _spatter_pool.is_empty():
		spatter = _create_spatter()
	else:
		spatter = _spatter_pool.pop_back()
	return spatter

func release_blood_spatter(spatter: Sprite2D) -> void:
	if not is_instance_valid(spatter) or spatter in _spatter_pool:
		return
	if spatter.get_parent():
		spatter.get_parent().remove_child(spatter)
	# Reset state so the next user gets a clean node
	spatter.position = Vector2.ZERO
	spatter.rotation = 0.0
	spatter.scale = Vector2.ONE
	spatter.modulate = Color.WHITE
	spatter.visible = true
	_spatter_pool.append(spatter)

func _create_spatter() -> Sprite2D:
	return BLOOD_SPATTER.instantiate()





func spawn_hit_blood_particle() -> GPUParticles2D:
	return _create_particle()

func release_hit_blood_particle(particle: GPUParticles2D) -> void:
	if not is_instance_valid(particle):
		return
	if particle.get_parent():
		particle.get_parent().remove_child(particle)
	particle.queue_free()

func _create_particle() -> GPUParticles2D:
	var particle: GPUParticles2D = HIT_BLOOD_PARTICLES.instantiate()
	particle.finished.connect(release_hit_blood_particle.bind(particle))
	return particle

func _on_particle_finished(particle: GPUParticles2D) -> void:
	release_hit_blood_particle.call_deferred(particle)
