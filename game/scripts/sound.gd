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
const FADE := 1.65
var voice: AudioStreamPlayer
var fading := {}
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
	effects = AudioStreamPlayer.new()
	effects.max_polyphony = 6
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
	elif effects:
		if voice:
			var old := voice
			fading[old].kill()
			var out := create_tween()
			fading[old] = out
			out.tween_property(old,"volume_linear",0.0,FADE).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
			out.tween_callback(func():
				music.erase(old)
				fading.erase(old)
				old.queue_free())
		voice = AudioStreamPlayer.new()
		music.append(voice)
		add_child(voice)
		voice.stream = CLIPS[clip]
		voice.stream.loop = true
		voice.volume_linear = 0.0
		voice.play(offset)
		voice.stream_paused = not enabled
		var incoming := create_tween()
		fading[voice] = incoming
		incoming.tween_property(voice,"volume_linear",0.63,FADE).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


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
