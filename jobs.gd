extends RefCounted
## Background work nobody waits for. The engine keeps such a task, and all that its function holds, until
## somebody collects it, and what is left when the app quits is freed after the scripts are gone: a crash.
## Works from any thread.

static var _ids: Array[int] = []
static var _lock := Mutex.new()


static func run(what: Callable) -> void:
	_lock.lock()
	for i in range(_ids.size() - 1, -1, -1):
		if WorkerThreadPool.is_task_completed(_ids[i]):
			WorkerThreadPool.wait_for_task_completion(_ids[i])
			_ids.remove_at(i)
	_ids.append(WorkerThreadPool.add_task(what))
	_lock.unlock()


## Before the app closes, on the main thread
static func finish() -> void:
	while true:
		_lock.lock()
		var left := _ids.duplicate()
		_ids.clear()
		_lock.unlock()
		if left.is_empty():
			return
		for id in left:
			WorkerThreadPool.wait_for_task_completion(id)
