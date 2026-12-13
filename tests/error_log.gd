extends Logger
## Test helper: collects engine and script errors while checks run (OS.add_logger).
## Not a global class; tests preload it.

var errors: Array[String] = []
var lock := Mutex.new()


func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, _error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
	lock.lock()
	errors.append("%s at %s (%s:%d)" % [rationale if rationale != "" else code, function, file.get_file(), line])
	lock.unlock()


func _log_message(_message: String, _error: bool) -> void:
	pass


func take() -> Array:
	## Errors so far, and a clean slate.
	lock.lock()
	var out: Array = errors.duplicate()
	errors.clear()
	lock.unlock()
	return out
