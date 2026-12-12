@tool
class_name DialogBox
extends DialogObserver
## A Text Box that can interface with JDiDialog.
##
## A Text Box that can interface with JDiDialog, and play sounds.

## The label that [DialogBox] uses to render text.
@export var label: RichTextLabel :
	set(value):
		label = value
		update_configuration_warnings()
## The default [member Timer.wait_time] set on [member timer], divided by 'talk_speed' when set in a DialogNode
@export var talk_time: float = 0.25

## The stream player that [DialogBox] uses to play speak sounds.
@export var stream_player: AudioStreamPlayer
## How many times a character has to be added to [member label] for a sound to be played. (2 = every other character)
@export var speak_rate: int = 3
## If [member stream_player]'s sounds should be instantly stopped when the node ends.
@export var stop_sounds_on_end: bool

## The initial [member AudioStreamPlayer.volume_linear] of [member stream_player]
var default_volume: float
## The initial [member AudioStreamPlayer.pitch_scale] of [member stream_player]
var default_pitch: float

## The timer that controls how often [member label] gets a character added
var timer := Timer.new()


func _init() -> void:
	add_child(timer, false, Node.INTERNAL_MODE_FRONT)


func _ready() -> void:
	update_configuration_warnings()
	if Engine.is_editor_hint():
		return
	if not label:
		printerr("DialogBox '" + name + "' could not find valid RichTextLabel")
	if not stream_player:
		printerr("DialogBox '" + name + "' could not find valid AudioStreamPlayer")
	else:
		default_volume = stream_player.volume_linear
		default_pitch = stream_player.pitch_scale



func _node_changed(title: String, node: Dictionary, character: JDiDialogCharacter, index: int) -> void:
	var text: String = node.text
	if node.text_type == "add":
		label.text += text
	else:
		label.visible_characters = 0
		label.text = text
	
	var time: float = talk_time / node.get("talk_speed", 1)
	var rate: int = speak_rate + node.get("speak_rate", 1)
	var volume: float = default_volume * node.get("speak_volume", 1)
	var pitch: float = default_pitch * node.get("speak_pitch", 1)
	var emotion: String = node.get("emotion", "default")
	var voice: String = node.get("voice", emotion)
	
	if stream_player:
		stream_player.volume_linear = volume
		stream_player.pitch_scale = pitch
		if character:
			var sound: AudioStream = character.sounds.get(voice, character.sounds.get(emotion, character.sounds.get("default")))
			if sound and sound != stream_player.stream:
				stream_player.stream = sound
	
	var rate_pos := 0
	timer.start(time)
	while label.visible_ratio < 1:
		label.visible_characters += 1
		rate_pos += 1
		if stream_player and rate_pos == rate:
			stream_player.play()
			rate_pos = 0
		await timer.timeout
	if timer.is_stopped():
		return
	timer.stop()
	if stream_player and stop_sounds_on_end:
		stream_player.stop()
	_states[title + str(index)] = 2


func _dialog_skipped(title: String, related_characters: Array[String], index: int, observer: DialogObserver) -> void:
	timer.stop()
	label.visible_ratio = 1
	timer.timeout.emit()


func _tree_finished(title: String) -> void:
	timer.stop()
	label.visible_ratio = 1
	timer.timeout.emit()
	label.text = ""


## Gets the type name of this observer.
func get_observer_type() -> String:
	return "box"


func _get_configuration_warnings() -> PackedStringArray:
	var warnings := PackedStringArray()
	if not label:
		warnings.append("This node does not have a label set, which is required to display any text")
	return warnings
