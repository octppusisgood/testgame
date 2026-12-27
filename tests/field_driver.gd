extends "res://check.gd"
## Deterministic test input at canvas coordinates. No desktop events or player profiles.
var pressed_keys=[]
var pressed_mouse=[]
var cursor_pos=Vector2(774,320)
var virtual_aim=true
func _ready():
	profile_root="user://field_simulation/profiles"
	test_root="user://field_simulation/cases/"
	pause_on_focus_loss=false
	super._ready()
	set_physics_process(false)
	set_process_input(false)
	view.muted=true
	point(cursor_pos)
func held(code:int)->bool:
	return binds.get(str(code),code) in pressed_keys
func mouse_held(button:MouseButton)->bool:
	return button in pressed_mouse
func press_key(code:int):
	var event=InputEventKey.new()
	event.keycode=code
	event.pressed=true
	_input(event)
func point(pos:Vector2):
	cursor_pos=pos
	field_ui.pointer_override=pos if virtual_aim else null
	var event=InputEventMouseMotion.new()
	event.position=pos
	_input(event)
func mouse(index:MouseButton,on:bool,pos:Vector2):
	point(pos)
	if not on: pressed_mouse.erase(index)
	elif index not in pressed_mouse: pressed_mouse.append(index)
	var event=InputEventMouseButton.new()
	event.position=pos
	event.button_index=index
	event.pressed=on
	_input(event)
func click_at(pos:Vector2,index:MouseButton=MOUSE_BUTTON_LEFT):
	mouse(index,true,pos)
	mouse(index,false,pos)
func step(frames=1):
	for frame in frames: _physics_process(1./60.)
func load_sample(id:String):
	pressed_keys.clear()
	pressed_mouse.clear()
	for g in Cases.LIST.size():
		for j in 6:
			if Cases.LIST[g][j][0]==id:
				group_id=g
				pick=j
				start_case()
				qa_help=0.
				just_saved=0.
				sim.note_time=0.
				return
	assert(false,"Unknown test scene "+id)
