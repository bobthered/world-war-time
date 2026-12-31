extends Node
## HTTP transport for discovery and explicit development world changes.


func get_base_url() -> String:
	if OS.has_feature("web"):
		# The playtest server serves the game and its limited API under one private path.
		var location = JavaScriptBridge.get_interface("window").location
		return str(location.origin) + str(location.pathname).get_base_dir()
	var override_url := OS.get_environment("WWT_API_BASE_URL").strip_edges()
	var configured_url := str(ProjectSettings.get_setting("world_api/base_url"))
	return (configured_url if override_url.is_empty() else override_url).trim_suffix("/")


func get_asset_manifest() -> Dictionary:
	return await _request_json("/api/assets")


func get_world() -> Dictionary:
	return await _request_json("/api/world")


func preview_reset() -> Dictionary:
	return await _request_json("/api/development/reset")


func reset_world(expected: String) -> Dictionary:
	return await _request_json("/api/development/reset",HTTPClient.METHOD_POST,{},1,expected)


func get_boss(tier: int) -> Dictionary:
	return await _request_json("/api/bosses/%d" % tier)


func get_asset_bytes(path: String, byte_count: int) -> PackedByteArray:
	var request := HTTPRequest.new()
	request.timeout = float(ProjectSettings.get_setting("world_api/timeout_seconds", 10.0))
	request.body_size_limit = byte_count
	request.max_redirects = 0
	add_child(request)
	if request.request(get_base_url().trim_suffix("/") + path) != OK:
		request.queue_free()
		return PackedByteArray()
	var response: Array = await request.request_completed
	request.queue_free()
	if response[0] != HTTPRequest.RESULT_SUCCESS or response[1] != 200:
		return PackedByteArray()
	return response[3]


func get_world_stats() -> Dictionary:
	return await _request_json("/api/world/stats")


func get_world_diagnostics(center: Vector2i, radius: int) -> Dictionary:
	return await _request_json("/api/world/diagnostics?x=%d&y=%d&radius=%d" % [
		center.x, center.y, radius
	])


func get_quadrant(coordinate: Vector2i) -> Dictionary:
	return await _request_json("/api/quadrants/%d/%d" % [coordinate.x, coordinate.y])


func acquire_quadrants(missing_coordinates: Array[Vector2i], level := 1, expected := "") -> Dictionary:
	# The caller supplies only missing coordinates. Never expand this list here.
	if missing_coordinates.is_empty() or missing_coordinates.size() > 9:
		return _failure("INVALID_REQUEST", "Supply 1–9 missing coordinates.")
	var coordinates: Array[Dictionary] = []
	var seen: Dictionary = {}
	for coordinate in missing_coordinates:
		if absi(coordinate.x) > 1000000 or absi(coordinate.y) > 1000000:
			return _failure("INVALID_REQUEST", "Coordinate exceeds the API bounds.")
		if seen.has(coordinate):
			return _failure("INVALID_REQUEST", "Coordinates must be unique.")
		seen[coordinate] = true
		coordinates.append({"x": coordinate.x, "y": coordinate.y})
	return await _request_json(
		"/api/quadrants/acquire", HTTPClient.METHOD_POST, {"coordinates": coordinates}, clampi(level, 0, preload("res://scripts/quadrant_discovery.gd").MAX_LEVEL), expected
	)


func _request_json(
	path: String, method: int = HTTPClient.METHOD_GET, payload: Dictionary = {}, level := 1, expected := ""
) -> Dictionary:
	# A separate node per request permits independent concurrent requests.
	var request := HTTPRequest.new()
	request.timeout = float(ProjectSettings.get_setting("world_api/timeout_seconds", 10.0))
	request.body_size_limit = 2 * 1024 * 1024
	request.max_redirects = 0
	add_child(request)
	var headers := PackedStringArray(["Accept: application/json"])
	var body := ""
	if method == HTTPClient.METHOD_POST:
		headers.append("Content-Type: application/json")
		if path == "/api/quadrants/acquire":
			headers.append("X-WWT-Level: %d" % level)
		if expected:
			headers.append("X-WWT-World: " + expected)
		body = JSON.stringify(payload)
	var start_error := request.request(get_base_url().trim_suffix("/") + path, headers, method, body)
	if start_error != OK:
		request.queue_free()
		return _failure("REQUEST_FAILED", error_string(start_error))
	var response: Array = await request.request_completed
	request.queue_free()
	var transport_result: int = response[0]
	var status: int = response[1]
	if transport_result != HTTPRequest.RESULT_SUCCESS:
		return _failure(
			"CONNECTION_FAILED",
			"Cannot reach %s (transport result %d). Check the server and try again."
			% [get_base_url(), transport_result], status
		)
	var parser := JSON.new()
	var bytes: PackedByteArray = response[3]
	if parser.parse(bytes.get_string_from_utf8()) != OK or not parser.data is Dictionary:
		return _failure("INVALID_RESPONSE", "The API did not return a JSON object.", status)
	var data: Dictionary = parser.data
	if status < 200 or status >= 300:
		var api_error: Variant = data.get("error")
		if api_error is Dictionary:
			return _failure(
				str(api_error.get("code", "HTTP_ERROR")),
				str(api_error.get("message", "API request failed.")), status
			)
		return _failure("HTTP_ERROR", "API returned HTTP %d." % status, status)
	return {"ok": true, "status": status, "data": data, "error": {}}


func _failure(code: String, message: String, status: int = 0) -> Dictionary:
	return {
		"ok": false, "status": status, "data": {},
		"error": {"code": code, "message": message}
	}
