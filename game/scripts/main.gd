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
	test_button.disabled = false
	if not response.ok:
		status_label.text = "%s: %s" % [response.error.code, response.error.message]
		return
	var data: Dictionary = response.data
	if data.get("schemaVersion") != 1 or not data.get("assets") is Array:
		status_label.text = "The server returned an unsupported asset manifest."
		return
	status_label.text = "Connected. API schema v1; %d asset(s) available." % data.assets.size()
