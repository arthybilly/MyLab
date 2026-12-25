extends Camera3D

var speed := 5.0
var drag := 0
var pivot := Vector3.ZERO
var start_position: Vector3
var pointer: Vector2
var surface: Control
var saving := false

func setup(area: Control, template: int):
    surface = area
    start_position = [Vector3(9,7,13),Vector3(6,5,11),Vector3(27,22,34)][template]
    reset()
    area.gui_input.connect(begin)
    get_window().focus_exited.connect(release)
    tree_exiting.connect(release)

func reset():
    pivot = Vector3.ZERO
    position = start_position
    look_at(pivot)
    speed = 5.0

func release():
    if drag:
        drag = 0
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
        if get_window().has_focus():
            get_window().warp_mouse(pointer)

func begin(event: InputEvent):
    if drag or not event is InputEventMouseButton or not event.pressed:
        return
    var key: int = event.button_index
    if key in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
        var step := -1.0 if key==MOUSE_BUTTON_WHEEL_UP else 1.0
        var radius := clampf(position.distance_to(pivot)*pow(1.16,step),0.15,300.0)
        position = pivot + basis.z*radius
    elif key in [MOUSE_BUTTON_RIGHT,MOUSE_BUTTON_MIDDLE] or (key==MOUSE_BUTTON_LEFT and event.alt_pressed):
        pointer = get_window().get_mouse_position()
        drag = key
        Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func keyboard_available() -> bool:
    var window := get_window()
    var focus := window.gui_get_focus_owner()
    return window.has_focus() and not (focus is LineEdit or focus is TextEdit or focus is SpinBox)

func handle_input(event: InputEvent):
    if event is InputEventKey and event.pressed and event.keycode==KEY_HOME and keyboard_available():
        reset()
        get_window().set_input_as_handled()
    if not drag:
        return
    if event is InputEventMouseButton:
        if event.button_index==drag and not event.pressed:
            release()
            # Let the GUI clear its pressed-button state on mouse up.
            return
        elif drag==MOUSE_BUTTON_RIGHT and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
            speed = clampf(speed*(1.25 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 0.8),0.25,100.0)
    elif event is InputEventMouseMotion:
        var motion: Vector2 = event.screen_relative
        var radius := position.distance_to(pivot)
        if drag==MOUSE_BUTTON_MIDDLE:
            var shift := (basis.y*motion.y-basis.x*motion.x)*radius*2*tan(deg_to_rad(fov/2))/maxf(1,surface.get_global_rect().size.y)
            position += shift
            pivot += shift
        else:
            rotation = Vector3(clampf(rotation.x-motion.y*0.003,-1.56,1.56),rotation.y-motion.x*0.003,0)
            if drag==MOUSE_BUTTON_LEFT:
                position = pivot + basis.z*radius
            else:
                pivot = position - basis.z*radius
    if event is InputEventMouse:
        get_window().set_input_as_handled()

func _process(dt: float):
    if not Input.is_key_pressed(KEY_S):
        saving = false
    if not keyboard_available():
        return
    # Yaw alone keeps horizontal speed independent of pitch.
    var heading := Basis(Vector3.UP,rotation.y)
    var d := heading.x*(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)))
    d += heading.z*(int(Input.is_key_pressed(KEY_S) and not saving)-int(Input.is_key_pressed(KEY_W)))
    d.y = int(Input.is_key_pressed(KEY_E))-int(Input.is_key_pressed(KEY_Q))
    var rate := 0.2 if Input.is_key_pressed(KEY_CTRL) else (4.0 if Input.is_key_pressed(KEY_SHIFT) else 1.0)
    var shift := d.normalized()*speed*rate*dt
    position += shift
    pivot += shift


