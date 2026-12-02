extends Node

const HIT_BLOOD_PARTICLES = preload("res://src/player/hit_blood_particles.tscn")
const BLOOD_SPATTER = preload("res://src/player/blood_spatter.tscn")

const SPATTER_PREWARM := 200
const PARTICLE_PREWARM := 50

var _spatter_pool: Array[Sprite2D] = []
var _particle_pool: Array[GPUParticles2D] = []


func _ready() -> void:
	for i in SPATTER_PREWARM:
		_spatter_pool.append(_create_spatter())
	for i in PARTICLE_PREWARM:
		_particle_pool.append(_create_particle())

func _exit_tree() -> void:
	# Pooled nodes are outside the tree, so they won't be freed automatically
	for s in _spatter_pool:
		if is_instance_valid(s):
			s.free()
	for p in _particle_pool:
		if is_instance_valid(p):
			p.free()
	_spatter_pool.clear()
	_particle_pool.clear()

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
	var particle: GPUParticles2D
	if _particle_pool.is_empty():
		particle = _create_particle()
	else:
		particle = _particle_pool.pop_back()
	particle.restart()
	particle.visible = true
	return particle

func release_hit_blood_particle(particle: GPUParticles2D) -> void:
	if not is_instance_valid(particle) or particle in _particle_pool:
		return
	if particle.get_parent():
		particle.get_parent().remove_child(particle)
	particle.emitting = false
	particle.position = Vector2.ZERO
	particle.rotation = 0.0
	particle.scale = Vector2.ONE
	particle.modulate = Color.WHITE
	particle.self_modulate = Color.WHITE
	particle.visible = false
	_particle_pool.append(particle)

func _create_particle() -> GPUParticles2D:
	var particle: GPUParticles2D = HIT_BLOOD_PARTICLES.instantiate()
	particle.finished.connect(_on_particle_finished.bind(particle))
	return particle

func _on_particle_finished(particle: GPUParticles2D) -> void:
	release_hit_blood_particle.call_deferred(particle)
