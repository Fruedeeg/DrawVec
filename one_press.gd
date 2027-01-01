extends Node
## Since Godot 4.8 the iPad reports a finger or pen that stays down for half a second as pressed a second time, writing
## slowly included. The app would begin the stroke again and lose what was there. It has its own way to tell a long press,
## so this keeps the second one away from everybody. It has to be the last node there is: the last one is asked first.


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed and event.long_press:
		get_viewport().set_input_as_handled()
