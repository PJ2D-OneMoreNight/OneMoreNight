extends RefCounted
## Muda a pasta user:// só durante esta execução, para os testes nunca mexerem nos highscores,
## conquistas, tutoriais e definições verdadeiros. Não altera o project.godot.
## A pasta é temporária: quem chama isolar() deve chamar apagar() antes de fechar.

const PASTA: String = "OneMoreNight-testes"
const CACHE_SHADERS: String = "shader_cache"
const FICHEIROS: Array[String] = ["highscores.cfg", "achievements.cfg", "tutorials.cfg", "settings.cfg"]


## Devolve false se não conseguir mudar a pasta. Nesse caso não se deve correr nada.
static func isolar() -> bool:
	var pasta_real := OS.get_user_data_dir()
	ProjectSettings.set_setting("application/config/use_custom_user_dir", true)
	ProjectSettings.set_setting("application/config/custom_user_dir_name", PASTA)
	var pasta_testes := OS.get_user_data_dir()
	if pasta_testes == pasta_real or not pasta_testes.ends_with(PASTA):
		return false
	# Restos de uma execução fechada a meio.
	apagar()
	if DirAccess.make_dir_recursive_absolute(pasta_testes) != OK:
		return false
	_copiar_pastas(pasta_real.path_join(CACHE_SHADERS), pasta_testes.path_join(CACHE_SHADERS))
	return true


## Apaga a pasta temporária. Só apaga a dos testes, nunca a verdadeira.
static func apagar() -> void:
	var pasta := OS.get_user_data_dir()
	if pasta.get_file() == PASTA:
		_apagar_pasta(pasta)


static func _apagar_pasta(pasta: String) -> void:
	if not DirAccess.dir_exists_absolute(pasta):
		return
	for ficheiro in DirAccess.get_files_at(pasta):
		DirAccess.remove_absolute(pasta.path_join(ficheiro))
	for subpasta in DirAccess.get_directories_at(pasta):
		_apagar_pasta(pasta.path_join(subpasta))
	DirAccess.remove_absolute(pasta)


## O Godot cria as pastas da cache de shaders ao arrancar, na pasta de dados verdadeira. Sem elas
## na pasta dos testes, dá um erro por cada shader que tenta guardar. Copia só as pastas.
static func _copiar_pastas(origem: String, destino: String) -> void:
	if not DirAccess.dir_exists_absolute(origem):
		return
	DirAccess.make_dir_recursive_absolute(destino)
	for pasta in DirAccess.get_directories_at(origem):
		_copiar_pastas(origem.path_join(pasta), destino.path_join(pasta))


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
