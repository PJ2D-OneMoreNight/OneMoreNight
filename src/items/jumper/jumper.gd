class_name Jumper extends Item

@onready var cooldown_timer: Timer = $CooldownTimer
@onready var trigger_area: Area2D = $TriggerArea

const JUMP_FORCE: float = 1500
var armed: bool = false

func _init() -> void:
	grid_shape = [
		[1, 1, 1, 1, 1],
		[1, 1, 1, 1, 1],
		[1, 1, 1, 1, 1],
	]

func _on_activate() -> void:
	armed = true
	trigger_area.set_deferred("monitoring", true)

func _on_deactivate() -> void:
	armed = false
	trigger_area.set_deferred("monitoring", false)

func _on_trigger_area_body_entered(body: Node2D) -> void:
	if !armed:
		return
	
	if body is not PlayerPart:
		return
	
	var part = body as PlayerPart
	if !part.player:
		return
	
	part.player.apply_knockback_direction(body, Vector2.UP, JUMP_FORCE, 0.1, true)
	lose_durability()
	
	armed = false
	cooldown_timer.start()


func _on_cooldown_timer_timeout() -> void:
	armed = true


func _on_broken() -> void:
	armed = false
	trigger_area.set_deferred("monitoring", false)
