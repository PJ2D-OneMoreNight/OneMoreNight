extends Node

const HIGHSCORES_PATH: String = "user://highscores.cfg"
const BASE_DAMAGE_THRESHOLD: float = 1000.0
const RANKS: Array[String] = ["F", "D", "C", "B", "A", "S"]
const RANK_THRESHOLD_MULTIPLIER: float = 1.15
const BASE_DAMAGE_MULTIPLIERS: Array[float] = [2.0, 1.7, 1.5, 1.2]
## Level after which the threshold grows by a fixed [constant LINEAR_THRESHOLD_STEP] per level.
const LINEAR_THRESHOLD_FROM_LEVEL: int = 3
## How much more damage each level after [constant LINEAR_THRESHOLD_FROM_LEVEL] asks for.
const LINEAR_THRESHOLD_STEP: float = 500.0
## How many highscores are kept (the best ones).
const MAX_HIGHSCORES: int = 10

var score: float = 0.0
## Blood the player has to buy bloodied items. It is earned exactly like the score,
## but spending it does not touch the score, and it is reset every run.
var blood: float = 0.0
var highscores: Array[float] = []
var damage_multipliers: Array[float] = BASE_DAMAGE_MULTIPLIERS.duplicate()
var _level_start_score: float = 0.0
var _level_start_blood: float = 0.0
var _level_start_highscores: Array[float] = []
## Highscore already saved for the current run, or -1 if none was saved yet.
var _run_highscore: float = -1.0

func _ready() -> void:
	_load_highscores()


func add_damage(damage: float) -> void:
	if not is_finite(damage):
		push_error("DamageManager: damage must be a finite number.")
		return
	if damage <= 0.0:
		return
	score += damage
	blood += damage


func get_threshold_for_level(level_number: int) -> float:
	if level_number < 1:
		push_error("DamageManager: level number must be positive.")
		return BASE_DAMAGE_THRESHOLD
	# Levels 1 to 3 grow faster (1000, 1500, 2500). From level 3 on (the endless run) every level
	# asks for a fixed amount more, so the run stays beatable for a long time.
	if level_number > LINEAR_THRESHOLD_FROM_LEVEL:
		return (
			get_threshold_for_level(LINEAR_THRESHOLD_FROM_LEVEL)
			+ LINEAR_THRESHOLD_STEP * (level_number - LINEAR_THRESHOLD_FROM_LEVEL)
		)
	return 250*(level_number*level_number) - 250*level_number + BASE_DAMAGE_THRESHOLD


func get_rank_thresholds_for_target(target: float) -> Array[float]:
	var thresholds: Array[float] = []
	var threshold := target
	for i in range(len(RANKS)):
		thresholds.append(threshold)
		if i == 0: # Ignore F rank
			continue
		threshold *= RANK_THRESHOLD_MULTIPLIER
	return thresholds


func get_rank_thresholds_for_level(level_number: int) -> Array[float]:
	return get_rank_thresholds_for_target(get_threshold_for_level(level_number))


func get_rank_thresholds(target: float = -1.0) -> Array[float]:
	if target <= 0.0:
		target = get_threshold_for_level(LevelManager.current_level_number)
	return get_rank_thresholds_for_target(target)


func get_rank_for_score(damage_or_score: float, target: float = -1.0) -> String:
	if target <= 0.0:
		target = get_threshold_for_level(LevelManager.current_level_number)
	var rank := RANKS[0]
	var thresholds := get_rank_thresholds_for_target(target)
	for index in range(thresholds.size()):
		if damage_or_score >= thresholds[index]:
			rank = RANKS[index]
	return rank


func get_rank_for_level(damage_or_score: float, level_number: int) -> String:
	return get_rank_for_score(damage_or_score, get_threshold_for_level(level_number))


func get_rank(damage_or_score: float, target: float = -1.0) -> String:
	return get_rank_for_score(damage_or_score, target)


## Blood the player has to buy bloodied items, as a whole number.
func get_blood() -> int:
	return maxi(floori(blood), 0)


## Spends [param amount] blood. Returns false (and spends nothing) if there is not enough.
func spend_blood(amount: int) -> bool:
	if amount < 0 or amount > get_blood():
		return false
	blood -= amount
	# Purchases happen between levels, so restarting the level must not give the blood back.
	_level_start_blood = maxf(_level_start_blood - amount, 0.0)
	return true


## Gives back [param amount] blood spent with [method spend_blood] (an undone purchase).
func refund_blood(amount: int) -> void:
	if amount <= 0:
		return
	blood += amount
	_level_start_blood += amount


## Passing a level costs its damage threshold in blood.
func pay_level_threshold(level_number: int) -> void:
	blood = maxf(blood - get_threshold_for_level(level_number), 0.0)


func start_new_run() -> void:
	score = 0.0
	blood = 0.0
	damage_multipliers = BASE_DAMAGE_MULTIPLIERS.duplicate()
	_level_start_score = 0.0
	_level_start_blood = 0.0
	_level_start_highscores = highscores.duplicate()
	_run_highscore = -1.0


func start_level() -> void:
	_level_start_score = score
	_level_start_blood = blood
	_level_start_highscores = highscores.duplicate()


func reset_current_level() -> void:
	score = _level_start_score
	blood = _level_start_blood
	highscores = _level_start_highscores.duplicate()


## Saves the current score as a highscore, keeping the score and blood so the run can go on.
## A run saved more than once (on the win screen, then again when the endless run ends) keeps a single
## entry with its latest score. Only the best [constant MAX_HIGHSCORES] are kept: a score below them
## is not saved.
func save_highscore() -> void:
	if score <= 0.0:
		return
	if _run_highscore >= 0.0:
		highscores.erase(_run_highscore)
		_run_highscore = -1.0
	elif highscores.size() >= MAX_HIGHSCORES and score <= highscores[MAX_HIGHSCORES - 1]:
		return
	_run_highscore = score
	highscores.append(score)
	_sort_and_trim_highscores()
	_save_highscores()


## Sorts the highscores from best to worst and drops all but the best [constant MAX_HIGHSCORES].
func _sort_and_trim_highscores() -> void:
	highscores.sort_custom(func(a: float, b: float) -> bool: return a > b)
	if highscores.size() > MAX_HIGHSCORES:
		highscores.resize(MAX_HIGHSCORES)


## Saves the current score as a highscore and clears the run.
func finish_game() -> void:
	save_highscore()
	score = 0.0
	blood = 0.0


func _load_highscores() -> void:
	var config := ConfigFile.new()
	var error := config.load(HIGHSCORES_PATH)
	if error == ERR_FILE_NOT_FOUND:
		return
	if error != OK:
		push_error("DamageManager: could not load highscores (error %d)." % error)
		return

	var saved_scores: Variant = config.get_value("scores", "highscores", [])
	if not saved_scores is Array:
		push_error("DamageManager: saved highscores are not a list.")
		return

	for saved_score in saved_scores:
		if saved_score is int or saved_score is float:
			var highscore := float(saved_score)
			if highscore > 0.0 and is_finite(highscore):
				highscores.append(highscore)
	# Files saved before the list was capped can hold more scores than are kept now.
	_sort_and_trim_highscores()


func _save_highscores() -> void:
	var config := ConfigFile.new()
	config.set_value("scores", "highscores", highscores)
	var error := config.save(HIGHSCORES_PATH)
	if error != OK:
		push_error("DamageManager: could not save highscores (error %d)." % error)
