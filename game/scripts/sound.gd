extends Node
## Keep music running across scene changes. The LAN web build may use
## Godot's Dummy driver, so it plays the same imported clips in the page.
const CLIPS := {
	"field": preload("res://audio/field.mp3"),
	"battle": preload("res://audio/battle.mp3"),
	"wardens": preload("res://audio/wardens.mp3"),
	"cinder": preload("res://audio/cinder.mp3"),
	"watch": preload("res://audio/watch.mp3"),
	"noon": preload("res://audio/noon.mp3"),
	"vale": preload("res://audio/vale.mp3"),
	"hit": preload("res://audio/hit.mp3"),
	"chop": preload("res://audio/chop.mp3")
}
const THEMES := ["wardens","cinder","watch","noon"]
var enabled := true
var bridge: JavaScriptObject
var music: Array[AudioStreamPlayer] = []
var current := ""
var phrases := []
var phase := 0
var left := 0.0
var fade: Tween
var channel := 0
var prepared := {}
var effects: AudioStreamPlayer


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if OS.has_feature("web"):
		bridge = JavaScriptBridge.get_interface("playtest")
		if bridge:
			for clip in ["vale", "hit", "chop"]:
				_prepare(clip)
			score("vale")
			return
	for i in 2:
		var voice := AudioStreamPlayer.new()
		music.append(voice)
		add_child(voice)
	effects = AudioStreamPlayer.new()
	add_child(effects)
	score("vale")


func _prepare(clip: String) -> void:
	if not prepared.has(clip):
		bridge.prepareAudio(clip, Marshalls.raw_to_base64(CLIPS[clip].data))
		prepared[clip] = true


static func arrangement(tier: int) -> Array:
	# The first four wardens have complete themes. Later cycles splice
	# four-bar phrases from the 120 BPM suite into their signature theme.
	var result := [THEMES[(tier - 1) % THEMES.size()]]
	var cycle := (tier - 1) / THEMES.size()
	while cycle > 0:
		result.append(cycle % 12)
		cycle /= 12
	return result


func score(track: String, tier := 0) -> void:
	var key := track + str(tier) if tier > 0 else track
	if key == current:
		return
	current = key
	phrases = arrangement(tier) if tier else [track]
	phase = 0
	_phrase()


func _process(delta: float) -> void:
	if not enabled or phrases.size() < 2:
		return
	left -= delta
	if left <= 0:
		phase = (phase + 1) % phrases.size()
		_phrase()


func _phrase() -> void:
	var clip: String = phrases[0] if phase == 0 else "wardens"
	var offset := 0.0
	if phase > 0:
		offset = float(phrases[phase]) * 8.0
	elif phrases.size() > 1:
		offset = float(phrases[1] % 4) * 8.0
	left = 16.0 if phase == 0 else 8.0
	if bridge:
		_prepare(clip)
		bridge.score(clip, offset, current)
	elif not music.is_empty():
		if fade:
			fade.kill()
		var old := music[channel]
		channel = 1 - channel
		var next := music[channel]
		next.stream = CLIPS[clip]
		next.stream.loop = true
		next.volume_db = -50
		next.play(offset)
		next.stream_paused = not enabled
		fade = create_tween().set_parallel()
		fade.tween_property(old,"volume_db",-50,0.38)
		fade.tween_property(next,"volume_db",-4,0.38)
		fade.chain().tween_callback(old.stop)


func set_enabled(value: bool) -> void:
	enabled = value
	if bridge:
		bridge.setSound(enabled)
	else:
		for voice in music:
			voice.stream_paused = not enabled
		if effects and not enabled:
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
