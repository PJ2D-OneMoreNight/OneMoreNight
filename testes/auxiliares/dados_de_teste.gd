extends RefCounted
## Muda a pasta user:// só durante esta execução, para os testes nunca mexerem nos highscores,
## conquistas, tutoriais e definições verdadeiros. Não altera o project.godot.

const PASTA: String = "OneMoreNight-testes"
const FICHEIROS: Array[String] = ["highscores.cfg", "achievements.cfg", "tutorials.cfg", "settings.cfg"]


## Devolve false se não conseguir mudar a pasta. Nesse caso não se deve correr nada.
static func isolar() -> bool:
	var pasta_real := OS.get_user_data_dir()
	ProjectSettings.set_setting("application/config/use_custom_user_dir", true)
	ProjectSettings.set_setting("application/config/custom_user_dir_name", PASTA)
	var pasta_testes := OS.get_user_data_dir()
	if pasta_testes == pasta_real or not pasta_testes.ends_with(PASTA):
		return false
	return DirAccess.make_dir_recursive_absolute(pasta_testes) == OK


## Põe os autoloads como numa instalação nova.
static func repor_estado() -> void:
	for ficheiro in FICHEIROS:
		if FileAccess.file_exists("user://" + ficheiro):
			DirAccess.remove_absolute("user://" + ficheiro)
	SlowMotion.reset()
	DebugManager.debug_mode = false
	DebugManager.free_bloodied = false
	DamageManager.highscores.clear()
	DamageManager.start_new_run()
	LevelManager.start_new_run()
	ItemsManager.confirm_bloodied_purchases()
	ItemsManager.item_scenes = [
		load("res://src/items/garlic/garlic.tscn"),
		load("res://src/items/spikes/spikes.tscn"),
		load("res://src/items/jumper/jumper.tscn"),
		load("res://src/items/holy_sprinkler/holy_sprinkler.tscn"),
	]
	AchievementManager._unlocked.clear()
	TutorialManager._config.clear()
