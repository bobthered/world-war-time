extends Node
## Keep music running across scene changes. The LAN web build may use
## Godot's Dummy driver, so it plays the same imported clips in the page.
const CLIPS := {
	"vale": preload("res://audio/vale.mp3"),
	"hit": preload("res://audio/hit.mp3"),
	"chop": preload("res://audio/chop.mp3")
}
var enabled := true
var bridge: JavaScriptObject
var music: AudioStreamPlayer
var effects: AudioStreamPlayer


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if OS.has_feature("web"):
		bridge = JavaScriptBridge.get_interface("playtest")
		if bridge:
			for name in CLIPS:
				bridge.prepareAudio(name, Marshalls.raw_to_base64(CLIPS[name].data))
			return
	music = AudioStreamPlayer.new()
	music.stream = CLIPS.vale
	music.stream.loop = true
	music.volume_db = -4
	add_child(music)
	effects = AudioStreamPlayer.new()
	add_child(effects)
	music.play()


func set_enabled(value: bool) -> void:
	enabled = value
	if bridge:
		bridge.setSound(enabled)
	elif music:
		music.stream_paused = not enabled
		if not enabled:
			effects.stop()


func effect(clip: String, pitch := 1.0) -> void:
	if not enabled:
		return
	if bridge:
		bridge.effect(clip, pitch)
	elif effects:
		effects.stream = CLIPS[clip]
		effects.pitch_scale = pitch
		effects.play()
