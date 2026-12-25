extends Node
const P = preload("res://ui/preferences.gd")
var hud := Label.new()
var settings := {}
var sounds := {}
var last_hit := false
var elapsed := 0.0
var frame_ms := 0.0
var window_size := Vector2i.ZERO
var initial_size := Vector2i.ZERO

func _ready():
    initial_size = get_window().size
    process_mode = PROCESS_MODE_ALWAYS
    get_window().focus_exited.connect(func(): mute(true))
    get_window().focus_entered.connect(func(): mute(false))
    get_parent().add_child(hud)
    hud.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
    hud.grow_horizontal = Control.GROW_DIRECTION_BEGIN
    hud.offset_right = -20
    hud.offset_left = -280
    hud.offset_top = 18
    hud.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    hud.add_theme_constant_override("outline_size",5)
    hud.add_theme_color_override("font_outline_color",Color("081a2b"))
    hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
    for k in ["hit","cue","end","click"]:
        var player := AudioStreamPlayer.new()
        add_child(player)
        sounds[k] = player
        player.stream = tone({"hit":990.0,"cue":660.0,"end":440.0,"click":520.0}[k],0.18 if k in ["cue","end"] else 0.065)

func tone(hz: float, duration: float) -> AudioStreamWAV:
    var sound := AudioStreamWAV.new()
    sound.format = AudioStreamWAV.FORMAT_16_BITS
    sound.mix_rate = 44100
    var bytes := PackedByteArray()
    bytes.resize(int(duration*44100)*2)
    for i in int(duration*44100):
        var t := float(i)/44100.0
        var envelope := minf(1,t*350)*pow(1-t/duration,3)
        bytes.encode_s16(i*2,roundi(11000*envelope*sin(TAU*hz*t)))
    sound.data = bytes
    return sound

func play(kind: String, data: Dictionary = {}):
    var d := settings if data.is_empty() else data
    if d.is_empty():
        return
    var amount: float = d.master*d["cue" if kind=="end" else kind]/10000.0
    if amount>0:
        sounds[kind].volume_db = linear_to_db(amount)
        sounds[kind].play()

func mute(background: bool):
    if not settings.is_empty():
        AudioServer.set_bus_mute(0,background and settings.mute)

func apply(d: Dictionary):
    var changed: bool = settings.is_empty() or settings.mode!=d.mode or settings.resolution!=d.resolution
    settings = d.duplicate()
    if changed:
        display(d.mode)
    DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if d.vsync else DisplayServer.VSYNC_DISABLED)
    get_viewport().msaa_3d = d.aa
    var env = get_node("../../Lighting").environment
    env.adjustment_enabled = d.brightness!=100
    env.adjustment_brightness = d.brightness/100.0
    mute(not get_window().has_focus())
    limit()

func display(mode: int):
    var win := get_window()
    if mode!=0:
        if win.mode==Window.MODE_WINDOWED:
            window_size = win.size
        win.mode = Window.MODE_EXCLUSIVE_FULLSCREEN if mode==1 else Window.MODE_FULLSCREEN
        return
    var restore := win.mode!=Window.MODE_WINDOWED
    if restore:
        win.mode = Window.MODE_WINDOWED
    if settings.resolution=="自动" and not restore and win.size==initial_size:
        return
    var parts: PackedStringArray = settings.resolution.split(" × ")
    var size := Vector2i(int(parts[0]),int(parts[1])) if parts.size()==2 else (window_size if restore and window_size.x>0 else initial_size)
    var bounds := DisplayServer.screen_get_usable_rect(win.current_screen)
    if size.x>=800 and size.y>=450 and bounds.size.x>0:
        win.size = size.min(DisplayServer.screen_get_size(win.current_screen))
        win.position = bounds.position + ((bounds.size-win.size)/2).max(Vector2i.ZERO) + Vector2i(0,28)

func limit():
    Engine.max_fps = P.MENU_LIMITS[settings.menu_cap] if get_tree().paused else (settings.cap if settings.limit==7 else P.LIMITS[settings.limit])

func _process(delta: float):
    if settings.is_empty():
        return
    var active := not get_tree().paused
    if active:
        var hit: bool = get_parent().target.tracking
        if hit and not last_hit:
            play("hit")
        last_hit = hit
    hud.visible = (settings.fps or settings.frametime) and get_parent().page!="workshop"
    if hud.visible:
        elapsed += delta
        frame_ms = lerpf(frame_ms,delta*1000,0.2)
        if elapsed>=0.15 or hud.text=="":
            elapsed = 0
            var parts := PackedStringArray()
            if settings.fps:
                parts.append("%d FPS" % Engine.get_frames_per_second())
            if settings.frametime:
                parts.append("%.2f ms" % frame_ms)
            hud.text = "   ".join(parts)


