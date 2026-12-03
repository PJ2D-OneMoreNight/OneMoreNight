class_name BloodiedHolySprinkler extends HolySprinkler
## Bloodied holy sprinkler: once something triggers it, it never stops
## spraying until it runs dry (or the run is reset). Has more durability.

## The spray session only ends when the tank is empty.
func _end_spray_session() -> void:
	if durability <= 0:
		super._end_spray_session()
