extends Logger
## Guarda os erros de script e os push_error, para o corredor os ligar ao teste que os causou.
## Um erro de script interrompe a função a meio: sem isto, o teste parecia ter passado.

var _erros: Array[String] = []
var _mutex := Mutex.new()


func _log_error(
	funcao: String,
	ficheiro: String,
	linha: int,
	codigo: String,
	razao: String,
	_editor_notify: bool,
	tipo: int,
	_backtraces: Array[ScriptBacktrace]
) -> void:
	var de_script := tipo == ERROR_TYPE_SCRIPT
	var de_push_error := tipo == ERROR_TYPE_ERROR and funcao == "push_error"
	if not de_script and not de_push_error:
		return
	var texto := razao if not razao.is_empty() else codigo
	if de_script:
		texto = "%s (%s:%d)" % [texto, ficheiro, linha]
	_mutex.lock()
	_erros.append(texto)
	_mutex.unlock()


func _log_message(_mensagem: String, _erro: bool) -> void:
	pass


## Devolve os erros guardados e esquece-os.
func recolher() -> Array[String]:
	_mutex.lock()
	var resultado := _erros.duplicate()
	_erros.clear()
	_mutex.unlock()
	return resultado
