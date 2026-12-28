extends Node
## Compiles every particle and custom shader once, at boot, so the game does not
## stutter the first time an item fires its particles mid-run.
##
## The project uses the Compatibility renderer (needed for Web), where ubershaders and
## the shader baker are not available: a shader compiles the first time it is drawn.
## Here each one is drawn for a few frames, nearly transparent and behind everything,
## while the team intro plays. Compiled shaders stay in memory for the whole session.

## Scenes whose particles and shader materials are warmed up. Their nodes are only
## read: the scenes are never added to the tree, so their scripts do not run.
const SCENE_PATHS: Array[String] = [
	"res://src/items/garlic/garlic.tscn",
	"res://src/items/spikes/spikes.tscn",
	"res://src/items/jumper/jumper.tscn",
	"res://src/items/silver_mace/silver_mace.tscn",
	"res://src/items/crucifix/crucifix.tscn",
	"res://src/items/holy_sprinkler/holy_sprinkler.tscn",
	"res://src/items/shotgun/shotgun.tscn",
	"res://src/items/sunlight_beam/sunlight_beam.tscn",
	"res://src/items/bloodied/garlic/bloodied_garlic.tscn",
	"res://src/items/bloodied/spikes/bloodied_spikes.tscn",
	"res://src/items/bloodied/jumper/bloodied_jumper.tscn",
	"res://src/items/bloodied/silver_mace/bloodied_silver_mace.tscn",
	"res://src/items/bloodied/crucifix/bloodied_crucifix.tscn",
	"res://src/items/bloodied/holy_sprinkler/bloodied_holy_sprinkler.tscn",
	"res://src/items/bloodied/shotgun/bloodied_shotgun.tscn",
	"res://src/items/item_spawner.tscn",
	"res://src/player/hit_blood_particles.tscn",
	"res://src/levels/full_meter_blood_particles.tscn",
	"res://src/levels/props/chandelier/glass_particles.tscn",
	"res://src/levels/props/torch/torch.tscn",
]

## Shaders that are applied from code rather than set in a scene.
const SHADER_PATHS: Array[String] = [
	"res://resources/shaders/item_grid.gdshader",
	"res://resources/shaders/item_outline.gdshader",
	"res://resources/shaders/crucifix_aura.gdshader",
	"res://resources/shaders/map_grid.gdshader",
	"res://resources/shaders/player_outline.gdshader",
	"res://resources/shaders/progress_sections.gdshader",
	"res://resources/shaders/shake_blur.gdshader",
	"res://resources/shaders/smoke_ball.gdshader",
	"res://resources/shaders/tutorial_spotlight.gdshader",
]

## Frames the warm-up nodes stay drawn; particles need a few to run their process shader.
const WARM_FRAMES: int = 8
## Low enough to be invisible, high enough that the renderer does not skip the draw.
const WARM_ALPHA: float = 0.02
const WARM_POSITION := Vector2(64, 64)

var _layer: CanvasLayer
var _root: Node2D


func _ready() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = -128
	add_child(_layer)
	_root = Node2D.new()
	_root.modulate = Color(1, 1, 1, WARM_ALPHA)
	_root.position = WARM_POSITION
	_layer.add_child(_root)
	_prewarm.call_deferred()


func _prewarm() -> void:
	var seen: Dictionary[Material, bool] = {}
	for path in SHADER_PATHS:
		var shader := load(path) as Shader
		if shader == null:
			continue
		var mat := ShaderMaterial.new()
		mat.shader = shader
		_add_shader_rect(mat, seen)

	for path in SCENE_PATHS:
		if not ResourceLoader.exists(path):
			continue
		var scene := load(path) as PackedScene
		if scene == null:
			continue
		var instance := scene.instantiate()
		_collect(instance, seen)
		instance.free()
		# Spread the loading over frames so the intro does not freeze in one go.
		await get_tree().process_frame

	for i in WARM_FRAMES:
		await get_tree().process_frame
	_layer.queue_free()


func _collect(node: Node, seen: Dictionary[Material, bool]) -> void:
	if node is GPUParticles2D:
		_add_particles(node)
	elif node is CanvasItem and node.material is ShaderMaterial:
		_add_shader_rect(node.material, seen)
	for child in node.get_children():
		_collect(child, seen)


func _add_particles(source: GPUParticles2D) -> void:
	if source.process_material == null:
		return
	var copy := GPUParticles2D.new()
	copy.process_material = source.process_material
	copy.material = source.material
	copy.texture = source.texture
	copy.trail_enabled = source.trail_enabled
	copy.draw_order = source.draw_order
	copy.local_coords = source.local_coords
	copy.amount = 1
	copy.lifetime = 0.1
	copy.emitting = true
	_root.add_child(copy)


func _add_shader_rect(mat: Material, seen: Dictionary[Material, bool]) -> void:
	if seen.has(mat):
		return
	seen[mat] = true
	var rect := ColorRect.new()
	rect.size = Vector2(4, 4)
	rect.material = mat
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(rect)
