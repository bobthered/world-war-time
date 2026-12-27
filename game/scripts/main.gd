extends Control

@onready var endpoint_label: Label = %Endpoint
@onready var test_button: Button = %TestConnection
@onready var status_label: Label = %Status


func _ready() -> void:
	endpoint_label.text = "Backend: " + WorldApi.get_base_url()
	test_button.pressed.connect(_test_connection)


func _test_connection() -> void:
	test_button.disabled = true
	status_label.text = "Connecting…"
	var response: Dictionary = await WorldApi.get_asset_manifest()
	if not response.ok:
		status_label.text = "%s: %s" % [response.error.code, response.error.message]
	elif response.data.get("schemaVersion") != 1 or not response.data.get("assets") is Array:
		status_label.text = "The server returned an unsupported asset manifest."
	else:
		# The manifest is static and remains available during a database outage.
		var stats: Dictionary = await WorldApi.get_world_stats()
		if not stats.ok:
			status_label.text = "API reachable. World storage check failed. " + stats.error.message
		elif not stats.data.has_all(["recipes", "areaKm2"]):
			status_label.text = "The server returned unsupported world statistics."
		else:
			status_label.text = "Connected. %d sectors covering %.2f km²." % [
				stats.data.recipes, stats.data.areaKm2
			]
	test_button.disabled = false
