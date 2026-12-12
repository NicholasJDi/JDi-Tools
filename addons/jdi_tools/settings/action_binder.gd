class_name ActionBinder
extends FoldableContainer

## The [InputMap] action this [ActionBinder] handles
@export var action: String
## The action used to cancel rebinding, any input mapped to this action will be unable to be bound.
@export var cancel_action := "ui_cancel"
## The max amount of [InputEvent]s this [ActionBinder] allows.
@export_range(1, 32) var event_limit := 5
## When [code]true[/code], adds a deadzone slider to the top of the [ActionBinder].
@export var include_deadzone: bool :
	set(value):
		include_deadzone = value
		if is_node_ready():
			update_deadzone(deadzone * 100)
## When [code]true[/code], prevents this action fom being modified.
@export var locked: bool :
	set(value):
		locked = value
		if is_node_ready():
			update_locked()
## If bind names should be clipped to fit the [ActionBinder]'s size.
@export var clip_text := false

var list := VBoxContainer.new()
var deadzone_slider := HBoxContainer.new()
var controls := HBoxContainer.new()

var active_bind: HBoxContainer

@onready var default_binds: Array[InputEvent] =\
		_defaults.get(action,InputMap.action_get_events(action))
@onready var binds := SettingsManager.get_value("binds",action,default_binds).duplicate() as Array[InputEvent]
@onready var _defaults: Dictionary = SettingsManager.defaults.get("binds", {})

@onready var default_deadzone: float =\
		_default_deadzones.get(action,InputMap.action_get_deadzone(action))
@onready var deadzone: float = SettingsManager.get_value("deadzones",action,default_deadzone)
@onready var _default_deadzones: Dictionary = SettingsManager.defaults.get("deadzones", {})


## Get the Text associated with a [param InputEvent].
static func get_input_text(input: InputEvent) -> String:
	var out := ""
	if input is InputEventKey:
		out += OS.get_keycode_string(input.get_keycode_with_modifiers())
	elif input is InputEventMouseButton:
		# apply modifiers
		if input.shift_pressed:
			out += "Shift + "
		if input.ctrl_pressed:
			out += "Ctrl + "
		if input.alt_pressed:
			out += "Alt + "
		if input.meta_pressed:
			out += "Meta + "
		# apply button
		match input.button_index:
			1:
				out += "Left Click"
			2:
				out += "Right Click"
			3:
				out += "Middle Click"
			4:
				out += "Scroll Up"
			5:
				out += "Scroll Down"
			6:
				out += "Scroll Left"
			7:
				out += "Scroll Right"
			8:
				out += "Backward Click"
			9:
				out += "Forward Click"
	elif input is InputEventJoypadButton:
		# apply button
		match input.button_index:
			0:
				out += "A Button"
			1:
				out += "B Button"
			2:
				out += "Y Button"
			3:
				out += "X Button"
			4:
				out += "Select"
			6:
				out += "Start"
			7:
				out += "Left Stick Press"
			8:
				out += "Right Stick Press"
			9:
				out += "Left Bumper"
			10:
				out += "Right Bumper"
			11:
				out += "DPad Up"
			12:
				out += "DPad Down"
			13:
				out += "DPad Left"
			14:
				out += "DPad Right"
	elif input is InputEventJoypadMotion:
		pass
	if out.is_empty():
		return input.as_text().replace(" - Physical", "")
	else:
		return out


func _ready() -> void:
	if title.is_empty():
		title = action.to_pascal_case()
	add_child(list)
	# Setup defaults
	if _defaults.is_empty():
		SettingsManager.defaults.binds = {}
	if not _defaults.has(action):
		SettingsManager.defaults.binds[action] = default_binds
	if _default_deadzones.is_empty():
		SettingsManager.defaults.deadzones = {}
	if not _default_deadzones.has(action):
		SettingsManager.defaults.deadzones[action] = default_deadzone
	# Add deadzone slider
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deadzone_slider.add_child(label)
	var slider := HSlider.new()
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_FILL
	deadzone_slider.add_child(slider)
	update_deadzone(deadzone * 100)
	slider.value_changed.connect(update_deadzone)
	list.add_child(deadzone_slider)
	if not include_deadzone:
		deadzone_slider.hide()
	# Add base controls
	var reset := Button.new()
	reset.text = "Reset binds"
	reset.connect("pressed", func():
		if not locked:
			reset_binds()
	)
	reset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls.add_child(reset)
	var new := Button.new()
	new.text = "+"
	new.connect("pressed", func():
		if not locked and list.get_child_count() - 1 <= event_limit:
			create_bind()
	)
	controls.add_child(new)
	list.add_child(controls)
	# Add the binds
	for input in binds.duplicate():
		create_bind(input)
	if locked:
		slider.editable = false
		controls.hide()


func _input(event: InputEvent) -> void:
	if not active_bind or not event.is_action_type():
		return
	accept_event()
	if event.is_echo():
		return
	elif event.is_released():
		update_bind(active_bind, event)
		active_bind = null
	elif cancel_action and event.is_action(cancel_action):
		update_bind(active_bind)
		active_bind = null
		return


## Reset all binds to default.[br][br]
## [b]Note:[/b] This does not reset [member deadzone], call [method update_deadzone] with no params to do so.
func reset_binds() -> void:
	for index in range(2,list.get_child_count()):
		list.get_child(2).free()
	binds.clear()
	SettingsManager.clear_key("binds",action)
	InputMap.action_erase_events(action)
	for input in default_binds:
		create_bind(input)


## Create a bind with [param input] as the initial [InputEvent].
func create_bind(input: InputEvent = InputEventKey.new()) -> HBoxContainer:
	var h_box := HBoxContainer.new()
	# rebind button
	var rebind := Button.new()
	rebind.connect("pressed", func():
		if not locked:
			active_bind = h_box
			rebind.text = "..."
	)
	rebind.connect("focus_exited", func():
		if not locked:
			active_bind = null
			update_bind(h_box)
	)
	rebind.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rebind.clip_text = clip_text
	h_box.add_child(rebind)
	# add/remove button
	var remove := Button.new()
	remove.text = "-"
	remove.connect("pressed", func():
		if not locked:
			remove_bind(h_box)
			controls.get_child(1).grab_focus()
	)
	h_box.add_child(remove)
	if locked:
		remove.hide()
	list.add_child(h_box)
	update_bind(h_box, input)
	return h_box


## Remove a [param bind].
func remove_bind(bind: HBoxContainer) -> void:
	var index := bind.get_index() - 2
	binds.remove_at(index)
	bind.queue_free()
	if are_binds_default():
		SettingsManager.clear_key("binds",action)
	else:
		SettingsManager.set_value("binds", action, binds)


## Update a [param bind].
func update_bind(bind: HBoxContainer, input: InputEvent = null) -> void:
	if bind.get_parent() == null:
		push_warning("Attempted to update a bind while not in the tree")
		return
	# Update the binds for this action
	var index := bind.get_index() - 2
	if input:
		if binds.size() == index:
			binds.append(input)
			InputMap.action_add_event(action, input)
		else:
			InputMap.action_erase_event(action,binds[index])
			binds[index] = input
			InputMap.action_add_event(action,input)
		# Update SettingsManager.config
		if are_binds_default():
			SettingsManager.clear_key("binds",action)
		else:
			SettingsManager.set_value("binds", action, binds)
	bind.get_child(0).text = get_input_text(binds[index])


## Set the [member deadzone].[br][br]
## [b]Note:[/b] [param new_deadzone] is 0-100 while [member deadzone] is 0.0=1.0
func update_deadzone(new_deadzone: int = default_deadzone * 100) -> void:
	deadzone_slider.get_child(0).text = "Deadzone (" + str(new_deadzone) + "%)"
	deadzone_slider.get_child(1).value = new_deadzone
	deadzone_slider.visible = include_deadzone
	deadzone = new_deadzone * 0.01
	InputMap.action_set_deadzone(action, deadzone)
	if deadzone == snapped(default_deadzone, 0.01):
		SettingsManager.clear_key("deadzones", action)
	else:
		SettingsManager.set_value("deadzones", action, deadzone)


func update_locked(new_locked: bool = locked) -> void:
		deadzone_slider.get_child(1).editable = !new_locked
		controls.visible = !new_locked
		for i in range(2, list.get_child_count()):
			var bind: HBoxContainer = list.get_child(i)
			bind.get_child(1).visible = !new_locked


## Returns if [member binds]'s event's match [member default_binds]'s
func are_binds_default() -> bool:
	var i: int = 0
	for input in default_binds:
		if not binds.size() > i or not input.is_match(binds[i]):
			return false
		i += 1
	return true
