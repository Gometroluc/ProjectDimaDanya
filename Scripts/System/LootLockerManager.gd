extends Node

signal session_started(success: bool)
signal name_updated(new_name: String)
signal score_submitted(success: bool, rank: int, score: int)
signal leaderboard_loaded(success: bool, items: Array)

var game_key: String = "dev_b45952c4d68d421d8488e0fb87823c7b"
var game_version: String = "0.1.0"
var development_mode: bool = true

var session_token: String = ""
var player_id: int = 0
var player_name: String = ""
var player_identifier: String = ""
var is_authenticated: bool = false
var is_authenticating: bool = false
var pending_callbacks: Array = []

var save_file_path: String = "user://lootlocker_profile.json"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_local_profile()
	start_session()

func _load_local_profile() -> void:
	if not FileAccess.file_exists(save_file_path):
		return
	var f = FileAccess.open(save_file_path, FileAccess.READ)
	if f:
		var json_str = f.get_as_text()
		var parsed = JSON.parse_string(json_str)
		if parsed is Dictionary:
			player_identifier = parsed.get("player_identifier", "")
			player_name = parsed.get("player_name", "")

func _save_local_profile() -> void:
	var f = FileAccess.open(save_file_path, FileAccess.WRITE)
	if f:
		var data = {
			"player_identifier": player_identifier,
			"player_name": player_name,
			"player_id": player_id
		}
		f.store_string(JSON.stringify(data))

func has_player_name() -> bool:
	return not player_name.strip_edges().is_empty()

func start_session(callback: Callable = Callable()) -> void:
	if is_authenticated:
		if callback.is_valid():
			callback.call(true)
		return

	if callback.is_valid():
		pending_callbacks.append(callback)

	if is_authenticating:
		return

	is_authenticating = true
	var http = HTTPRequest.new()
	add_child(http)

	var url = "https://api.lootlocker.io/game/v2/session/guest"
	var payload = {
		"game_key": game_key,
		"game_version": game_version,
		"development_mode": development_mode
	}
	if not player_identifier.is_empty():
		payload["player_identifier"] = player_identifier

	var body = JSON.stringify(payload)
	var headers = ["Content-Type: application/json"]

	http.request_completed.connect(func(result: int, response_code: int, _headers: PackedStringArray, response_body: PackedByteArray):
		http.queue_free()
		is_authenticating = false

		if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
			session_started.emit(false)
			_flush_callbacks(false)
			return

		var parsed = JSON.parse_string(response_body.get_string_from_utf8())
		if parsed is Dictionary and parsed.get("success", false):
			session_token = parsed.get("session_token", "")
			player_id = parsed.get("player_id", 0)
			var new_ident = parsed.get("player_identifier", "")
			if not new_ident.is_empty():
				player_identifier = new_ident
			
			var api_name = parsed.get("player_name", "")
			if not api_name.is_empty():
				player_name = api_name

			is_authenticated = true
			_save_local_profile()

			if not player_name.is_empty() and api_name != player_name:
				set_player_name(player_name)

			session_started.emit(true)
			_flush_callbacks(true)
		else:
			session_started.emit(false)
			_flush_callbacks(false)
	)

	var err = http.request(url, headers, HTTPClient.METHOD_POST, body)
	if err != OK:
		http.queue_free()
		is_authenticating = false
		session_started.emit(false)
		_flush_callbacks(false)

func _flush_callbacks(success: bool) -> void:
	var cbs = pending_callbacks.duplicate()
	pending_callbacks.clear()
	for cb in cbs:
		if cb.is_valid():
			cb.call(success)

func set_player_name(new_name: String, callback: Callable = Callable()) -> void:
	var clean_name = new_name.strip_edges()
	if clean_name.is_empty():
		if callback.is_valid():
			callback.call(false)
		return

	player_name = clean_name
	_save_local_profile()
	name_updated.emit(player_name)

	if not is_authenticated:
		start_session(func(succ: bool):
			if succ:
				set_player_name(clean_name, callback)
			elif callback.is_valid():
				callback.call(false)
		)
		return

	var http = HTTPRequest.new()
	add_child(http)

	var url = "https://api.lootlocker.io/game/player/name"
	var headers = [
		"Content-Type: application/json",
		"x-session-token: " + session_token
	]
	var body = JSON.stringify({"name": clean_name})

	http.request_completed.connect(func(result: int, response_code: int, _headers: PackedStringArray, response_body: PackedByteArray):
		http.queue_free()
		var success = (result == HTTPRequest.RESULT_SUCCESS and response_code >= 200 and response_code < 300)
		if success:
			var parsed = JSON.parse_string(response_body.get_string_from_utf8())
			if parsed is Dictionary and parsed.has("name"):
				player_name = parsed["name"]
				_save_local_profile()
		if callback.is_valid():
			callback.call(success)
	)

	var err = http.request(url, headers, HTTPClient.METHOD_PATCH, body)
	if err != OK:
		http.queue_free()
		if callback.is_valid():
			callback.call(false)

func submit_score(leaderboard_key: String, time_in_ms: int, callback: Callable = Callable()) -> void:
	if time_in_ms <= 0:
		if callback.is_valid():
			callback.call(false, 0, time_in_ms)
		return

	if not is_authenticated:
		start_session(func(succ: bool):
			if succ:
				submit_score(leaderboard_key, time_in_ms, callback)
			elif callback.is_valid():
				callback.call(false, 0, time_in_ms)
		)
		return

	var http = HTTPRequest.new()
	add_child(http)

	var url = "https://api.lootlocker.io/game/leaderboards/" + leaderboard_key + "/submit"
	var headers = [
		"Content-Type: application/json",
		"x-session-token: " + session_token
	]
	var body = JSON.stringify({"score": time_in_ms})

	http.request_completed.connect(func(result: int, response_code: int, _headers: PackedStringArray, response_body: PackedByteArray):
		http.queue_free()
		var success = (result == HTTPRequest.RESULT_SUCCESS and response_code >= 200 and response_code < 300)
		var rank = 0
		var score = time_in_ms
		if success:
			var parsed = JSON.parse_string(response_body.get_string_from_utf8())
			if parsed is Dictionary:
				rank = int(parsed.get("rank", 0))
				score = int(parsed.get("score", time_in_ms))
		elif leaderboard_key == "infinite" and response_code == 404:
			var global_node = get_node_or_null("/root/Global")
			var best_local = time_in_ms
			if is_instance_valid(global_node) and global_node.has_method("get_infinite_best_score"):
				best_local = maxi(time_in_ms, global_node.get_infinite_best_score())
			success = true
			rank = 1
			score = best_local
		score_submitted.emit(success, rank, score)
		if callback.is_valid():
			callback.call(success, rank, score)
	)

	var err = http.request(url, headers, HTTPClient.METHOD_POST, body)
	if err != OK:
		http.queue_free()
		score_submitted.emit(false, 0, time_in_ms)
		if callback.is_valid():
			callback.call(false, 0, time_in_ms)

func get_leaderboard(leaderboard_key: String, count: int = 50, callback: Callable = Callable()) -> void:
	if not is_authenticated:
		start_session(func(succ: bool):
			if succ:
				get_leaderboard(leaderboard_key, count, callback)
			elif leaderboard_key == "infinite":
				var fallback_items = _normalize_infinite_items([])
				if callback.is_valid():
					callback.call(true, fallback_items)
			elif callback.is_valid():
				callback.call(false, [])
		)
		return

	var http = HTTPRequest.new()
	add_child(http)

	var url = "https://api.lootlocker.io/game/leaderboards/" + leaderboard_key + "/list?count=" + str(count)
	var headers = [
		"x-session-token: " + session_token
	]

	http.request_completed.connect(func(result: int, response_code: int, _headers: PackedStringArray, response_body: PackedByteArray):
		http.queue_free()
		var success = (result == HTTPRequest.RESULT_SUCCESS and response_code >= 200 and response_code < 300)
		var items: Array = []
		if success:
			var parsed = JSON.parse_string(response_body.get_string_from_utf8())
			if parsed is Dictionary and parsed.has("items") and parsed["items"] is Array:
				items = parsed["items"]
		if leaderboard_key == "infinite":
			if success or response_code == 404:
				success = true
				items = _normalize_infinite_items(items)
		leaderboard_loaded.emit(success, items)
		if callback.is_valid():
			callback.call(success, items)
	)

	var err = http.request(url, headers, HTTPClient.METHOD_GET)
	if err != OK:
		http.queue_free()
		leaderboard_loaded.emit(false, [])
		if callback.is_valid():
			callback.call(false, [])

func _normalize_infinite_items(raw_items: Array) -> Array:
	var items: Array = []
	for it in raw_items:
		if it is Dictionary:
			items.append(it.duplicate(true))

	var global_node = get_node_or_null("/root/Global")
	var local_best = 0
	if is_instance_valid(global_node) and global_node.has_method("get_infinite_best_score"):
		local_best = global_node.get_infinite_best_score()

	if local_best > 0:
		var found_me = false
		var my_id = player_id
		var my_name = player_name if not player_name.is_empty() else "player"
		for it in items:
			var mid = int(it.get("member_id", 0))
			var p_dict = it.get("player", {})
			var pn = p_dict.get("name", "") if p_dict is Dictionary else ""
			if (my_id > 0 and mid == my_id) or (not player_name.is_empty() and pn == player_name):
				found_me = true
				if local_best > int(it.get("score", 0)):
					it["score"] = local_best
				break
		if not found_me:
			items.append({
				"member_id": my_id if my_id > 0 else 1,
				"score": local_best,
				"rank": 1,
				"player": {"name": my_name}
			})

	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("score", 0)) > int(b.get("score", 0))
	)
	for i in range(items.size()):
		items[i]["rank"] = i + 1
	return items

func format_time_ms(ms: int) -> String:
	var total_seconds = float(ms) / 1000.0
	return format_time_sec(total_seconds)

func format_time_sec(total_seconds: float) -> String:
	var minutes = int(total_seconds / 60.0)
	var seconds = int(fmod(total_seconds, 60.0))
	var centiseconds = int(fmod(total_seconds, 1.0) * 100.0)
	return "%02d:%02d.%02d" % [minutes, seconds, centiseconds]

func get_total_fastest_leaderboard(level_keys: Array, callback: Callable = Callable()) -> void:
	if not is_authenticated:
		start_session(func(succ: bool):
			if succ:
				get_total_fastest_leaderboard(level_keys, callback)
			elif callback.is_valid():
				callback.call(false, [])
		)
		return

	if level_keys.is_empty():
		if callback.is_valid():
			callback.call(true, [])
		return

	var pending_count = {"val": level_keys.size()}
	var all_results = {}

	for l_key in level_keys:
		var k = str(l_key)
		get_leaderboard(k, 50, func(_succ: bool, items: Array):
			all_results[k] = items
			pending_count["val"] -= 1
			if pending_count["val"] == 0:
				_process_total_leaderboard(level_keys, all_results, callback)
		)

func _process_total_leaderboard(level_keys: Array, all_results: Dictionary, callback: Callable) -> void:
	var player_times = {}
	var player_names = {}

	for l_key in level_keys:
		var k = str(l_key)
		var items = all_results.get(k, [])
		for it in items:
			if not it is Dictionary:
				continue
			var score = int(it.get("score", 0))
			if score <= 0:
				continue
			var member_id = int(it.get("member_id", 0))
			if member_id <= 0:
				continue
			var p_dict = it.get("player", {})
			var p_name = ""
			if p_dict is Dictionary:
				p_name = p_dict.get("name", "")
			if not player_times.has(member_id):
				player_times[member_id] = {}
			if not player_times[member_id].has(k) or score < player_times[member_id][k]:
				player_times[member_id][k] = score
			if not p_name.is_empty():
				player_names[member_id] = p_name

	var global_node = get_node_or_null("/root/Global")
	var my_id = player_id
	if my_id > 0 and is_instance_valid(global_node) and global_node.has_method("get_level_best_time"):
		if not player_times.has(my_id):
			player_times[my_id] = {}
		if not player_names.has(my_id) and not player_name.is_empty():
			player_names[my_id] = player_name
		for l_key in level_keys:
			var k = str(l_key)
			var local_best = global_node.get_level_best_time(k)
			if local_best > 0:
				if not player_times[my_id].has(k) or local_best < player_times[my_id][k]:
					player_times[my_id][k] = local_best

	var completed_items: Array = []
	for member_id in player_times.keys():
		var times = player_times[member_id]
		var completed_all = true
		var total_time = 0
		for l_key in level_keys:
			var k = str(l_key)
			if not times.has(k) or times[k] <= 0:
				completed_all = false
				break
			total_time += times[k]
		if completed_all:
			var name = player_names.get(member_id, "")
			if name.is_empty():
				name = "player " + str(member_id)
			completed_items.append({
				"member_id": member_id,
				"player": {"name": name},
				"score": total_time
			})

	completed_items.sort_custom(func(a, b): return int(a.get("score", 0)) < int(b.get("score", 0)))

	for i in range(completed_items.size()):
		completed_items[i]["rank"] = i + 1

	if callback.is_valid():
		callback.call(true, completed_items)
