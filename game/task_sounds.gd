extends Node

const CLIPS := {
	"paw_step": preload("res://assets/foley/paw_step.wav"),
	"claw_scrub": preload("res://assets/foley/claw_scrub.wav"),
	"star_shimmer": preload("res://assets/foley/star_shimmer.wav"),
	"printer_feed": preload("res://assets/foley/printer_feed.wav"),
	"printer_jam": preload("res://assets/foley/printer_jam.wav"),
	"printer_eject": preload("res://assets/foley/printer_eject.wav"),
	"brush": preload("res://assets/foley/brush.wav"),
	"ceramic": preload("res://assets/foley/ceramic.wav"),
	"click": preload("res://assets/foley/click.wav"),
	"cloth": preload("res://assets/foley/cloth.wav"),
	"paper": preload("res://assets/foley/paper.wav"),
	"peel": preload("res://assets/foley/peel.wav"),
	"pencil": preload("res://assets/foley/pencil.wav"),
	"staple": preload("res://assets/foley/staple.wav"),
	"thud": preload("res://assets/foley/thud.wav"),
}
const FEEDBACK := {
	"packed": preload("res://assets/feedback/packed.wav"),
	"evicted": preload("res://assets/feedback/evicted.wav"),
	"success": preload("res://assets/feedback/success.wav"),
	"failure": preload("res://assets/feedback/failure.wav"),
}
const EVICTION_SPEED := 1.67
const POUR = preload("res://assets/foley/pour.wav")
const GAIN := {"brush":-16.0, "cloth":-17.0, "pencil":-17.0, "paper":-15.0, "ceramic":-17.0,
	"paw_step":-20.0, "claw_scrub":-17.0, "star_shimmer":-12.0,
	"printer_feed":-20.0, "printer_jam":-16.0, "printer_eject":-17.0}

var pour_player: AudioStreamPlayer
var feedback_player: AudioStreamPlayer
var voices: Dictionary[String, AudioStreamPlayer] = {}
var feedback_players: Dictionary[String, AudioStreamPlayer] = {}
var last_played := {}
var printer_state := ""
var feed_in := 0.0
var variation := RandomNumberGenerator.new()


func _ready() -> void:
	pour_player = AudioStreamPlayer.new()
	var stream := POUR.duplicate() as AudioStreamWAV
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = stream.data.size() >> 1
	pour_player.stream = stream
	pour_player.volume_db = -13.0
	add_child(pour_player)
	for cue: String in CLIPS:
		var voice := AudioStreamPlayer.new()
		voice.stream = CLIPS[cue]
		voice.volume_db = GAIN.get(cue, -13.0)
		voice.max_polyphony = 2
		add_child(voice)
		voices[cue] = voice
	for cue: String in FEEDBACK:
		var voice := AudioStreamPlayer.new()
		voice.stream = FEEDBACK[cue]
		voice.volume_db = -12.0
		voice.pitch_scale = EVICTION_SPEED if cue == "evicted" else 1.0
		add_child(voice)
		feedback_players[cue] = voice


func hit(cue: String, interval_ms := 70) -> void:
	var now := Time.get_ticks_msec()
	if now - int(last_played.get(cue, -interval_ms)) < interval_ms:
		return
	last_played[cue] = now
	var voice := voices[cue]
	voice.pitch_scale = variation.randf_range(.93, 1.07)
	voice.play()


func set_pouring(enabled: bool) -> void:
	if enabled and not pour_player.playing:
		pour_player.play()
	elif not enabled and pour_player.playing:
		pour_player.stop()


func feedback(cue: String) -> void:
	stop_feedback()
	feedback_player = feedback_players[cue]
	feedback_player.play()


func stop_feedback() -> void:
	if feedback_player != null:
		feedback_player.stop()


func eviction_cue_length() -> float:
	return FEEDBACK.evicted.get_length() / EVICTION_SPEED


func update_printer(state: String, delta: float) -> void:
	if printer_state != state:
		printer_state = state
		feed_in = 0.0
		voices.printer_feed.stop()
		match state:
			"jam": hit("printer_jam")
			"output": hit("printer_eject")
	if state in ["printing","tail"]:
		feed_in -= delta
		if feed_in <= 0.0:
			hit("printer_feed")
			feed_in = .34
