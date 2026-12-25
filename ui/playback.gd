extends Control

signal closed
const UI = preload("res://workshop/widgets.gd")
const Rec = preload("res://scripts/recording.gd")
const ORANGE = Color("ff882e")
const BLUE = Color("0075ed")
var movie := {}
var clock := 0.0
var index := 0
var playing := true
var style_index := -1
var stage := Node3D.new()
var cam := Camera3D.new()
var actor = preload("res://scenes/target.tscn").instantiate()
var cross := preload("res://ui/crosshair.gd").new()
var slider := HSlider.new()
var stamp: Label
var toggle: Button
var speed_before_drag := false

func setup(world: Node3D,r: Dictionary,config: Dictionary,stream: Dictionary):
    movie = stream
    set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    world.add_child(stage)
    stage.process_mode = Node.PROCESS_MODE_DISABLED
    cam.name = "Camera"
    cam.keep_aspect = Camera3D.KEEP_WIDTH
    stage.add_child(cam)
    stage.add_child(actor)
    actor.start(r.id,config)
    cam.make_current()
    add_child(cross)
    cross.mouse_filter = MOUSE_FILTER_IGNORE
    cross.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    var header := UI.panel(self,Color("102339ed"),9,10)
    header.position = Vector2(16,16)
    var top := UI.box(header,true,14)
    UI.button(top,"‹  返回",closed.emit)
    UI.label(top,r.title+"   /   训练回放",16)
    UI.label(top,"● 瞄准",14,ORANGE)
    UI.label(top,"● 目标",14,Color("67b6ff"))
    var bottom := UI.panel(self,Color("102339ef"),12,12)
    bottom.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
    bottom.offset_left = 20
    bottom.offset_right = -20
    bottom.offset_top = -84
    bottom.offset_bottom = -18
    var controls := UI.box(bottom,true,16)
    toggle = UI.button(controls,"暂停",toggle_play,true)
    controls.add_child(slider)
    slider.size_flags_horizontal = SIZE_EXPAND_FILL
    slider.max_value = r.time
    slider.step = 0.001
    slider.drag_started.connect(func():
        speed_before_drag = playing
        playing = false)
    slider.drag_ended.connect(func(_changed):
        playing = speed_before_drag and clock<slider.max_value
        refresh_button())
    slider.value_changed.connect(seek)
    stamp = UI.label(controls,"",15)
    stamp.custom_minimum_size.x = 150
    seek(0.0)

func _exit_tree():
    if is_instance_valid(stage):
        stage.queue_free()

func refresh_button():
    toggle.text = "暂停" if playing else "播放"

func toggle_play():
    if clock>=slider.max_value:
        seek(0)
    playing = not playing
    refresh_button()

func _process(dt: float):
    if playing:
        seek(clock+dt)

func seek(at: float):
    clock = clampf(at,0,slider.max_value)
    if clock>=slider.max_value:
        playing = false
    refresh_button()
    slider.set_value_no_signal(clock)
    stamp.text = "%05.2f / %05.2f 秒"%[clock,slider.max_value]
    var times: PackedFloat32Array = movie.times
    index = maxi(0,times.bsearch(clock,false)-1)
    var after := mini(index+1,times.size()-1)
    var blend := clampf((clock-times[index])/maxf(0.000001,times[after]-times[index]),0,1)
    var a: Vector3 = movie.poses[index]
    var b: Vector3 = movie.poses[after]
    cam.rotation = Vector3(lerp_angle(a.x,b.x,blend),lerp_angle(a.y,b.y,blend),0)
    cam.fov = a.z
    var n: int = movie.count
    var state: int = movie.flags[index]
    if movie.flags[after]&Rec.CUT:
        blend = 0
    for j in n:
        var p: Vector3 = movie.centers[index*n+j]
        var q: Vector3 = movie.centers[after*n+j]
        actor.balls[j].global_position = p.lerp(q,blend)
        actor.balls[j].visible = (state&Rec.VISIBLE)!=0
    actor.material.albedo_color = actor.data.active if state&Rec.LIT else actor.idle_color
    if actor.mode==12:
        actor.barrier.global_position = cam.global_position+Vector3.FORWARD*actor.data.depth/2
    var style: int = movie.styles.size()-1
    while style>0 and movie.styles[style].at>clock:
        style -= 1
    if style!=style_index:
        style_index = style
        cross.configure(movie.styles[style].prefs)
    queue_redraw()

func project(p: Vector3) -> Vector2:
    if cam.is_position_behind(p):
        return Vector2.INF
    var px := cam.unproject_position(p)
    return px if Rect2(Vector2.ZERO,size).grow(40).has_point(px) else Vector2.INF

func trace(a: Vector2,b: Vector2,color: Color,alpha: float):
    if a.is_finite() and b.is_finite() and a.distance_squared_to(b)>0.001:
        draw_line(a,b,Color(color,alpha),2.6,true)

func _draw():
    if not movie:
        return
    var prev := size/2
    var last := project(actor.ball.global_position)
    var connected: bool = actor.ball.visible
    var n: int = movie.count
    for i in range(index,-1,-1):
        var fade: float = 1-clock+movie.times[i]
        if fade<=0:
            break
        var pose: Vector3 = movie.poses[i]
        var aim := project(cam.global_position-Basis.from_euler(Vector3(pose.x,pose.y,0)).z*10)
        trace(prev,aim,ORANGE,fade)
        prev = aim
        if i>0 and movie.flags[i]&Rec.CUT and movie.flags[i-1]&Rec.VISIBLE:
            for j in n:
                var old: Vector3 = movie.centers[(i-1)*n+j]
                if old!=movie.centers[i*n+j] or not (movie.flags[i]&Rec.VISIBLE):
                    var marker := project(old)
                    if marker.is_finite():
                        draw_circle(marker,6,Color(BLUE,fade),false,2,true)
        if n==1:
            var p: Vector3 = movie.centers[i]
            var px := project(p)
            var visible_now: bool = (movie.flags[i]&Rec.VISIBLE)!=0
            if connected and visible_now:
                trace(last,px,BLUE,fade)
            last = px
            connected = visible_now and not (movie.flags[i]&Rec.CUT)
