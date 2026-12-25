extends Control

const UI = preload("res://workshop/widgets.gd")
const Data = preload("res://workshop/motion_data.gd")
const Motor = preload("res://workshop/motion_controller.gd")
const RATES = [0.1,0.25,0.5,1,2,4]
const GOLD = Color("ffcc71")
var editor
var cam: Camera3D
var bar: PanelContainer
var play: Button
var scope := OptionButton.new()
var rate := OptionButton.new()
var actors := []
var running := false
var marks := {}
var active := ""
var plane: Plane
var start: Vector3
var axis: Vector3

func setup(e):
    editor = e
    cam = e.camera
    hide()
    mouse_filter = MOUSE_FILTER_IGNORE
    set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    bar = UI.panel(self,Color("0b1b30ee"),6,8)
    bar.set_anchors_preset(PRESET_CENTER_BOTTOM)
    bar.grow_horizontal = GROW_DIRECTION_BOTH
    bar.grow_vertical = GROW_DIRECTION_BEGIN
    bar.offset_bottom = -12
    var row := UI.box(bar,true,5)
    for control in [scope,rate]:
        row.add_child(control)
        control.focus_mode = FOCUS_NONE
        control.add_theme_font_size_override("font_size",14)
    scope.add_item("当前目标")
    scope.add_item("全部目标")
    scope.item_selected.connect(func(_i): restart())
    for v in RATES:
        rate.add_item(str(v)+" ×")
    rate.select(3)
    play = e.tool_button(row,"▶ 预览",toggle)
    play.custom_minimum_size.x = 75
    e.tool_button(row,"复位",stop)

func stop():
    for a in actors:
        if is_instance_valid(a.obj):
            a.obj.show()
        if is_instance_valid(a.copy):
            a.copy.free()
    actors.clear()
    marks.clear()
    running = false
    play.text = "▶ 预览"
    editor.last_pointer = Vector2.INF

func restart():
    if actors:
        var paused := not running
        stop()
        toggle()
        if paused and running:
            toggle()

func toggle():
    if actors.is_empty():
        var arena := Motor.Collision.new()
        arena.build(editor.objects)
        for obj in editor.objects.get_children():
            if obj.role!="target" or obj.motion.type==0 or (scope.selected==0 and obj!=editor.selection.selected):
                continue
            var motor := Motor.new()
            var error := motor.setup(obj,arena)
            if error:
                stop()
                editor.flash(obj.title+" · "+error)
                return
            var copy := MeshInstance3D.new()
            copy.mesh = obj.mesh
            copy.material_override = obj.material_override
            copy.transform = obj.transform
            copy.position = motor.position()
            editor.objects.get_parent().add_child(copy)
            obj.hide()
            actors.append({"copy":copy,"obj":obj,"motor":motor})
        if actors.is_empty():
            editor.flash("请先设置目标运动方式")
            return
    running = not running
    play.text = "Ⅱ 暂停" if running else "▶ 继续"

func _process(dt: float):
    if not visible:
        return
    if running and not editor.modal:
        for a in actors:
            a.copy.position = a.motor.advance(dt*RATES[rate.selected])
    queue_redraw()

func screen(p: Vector3) -> Vector2:
    return cam.unproject_position(p)*size/Vector2(editor.view.size)

func stroke(a: Vector3,b: Vector3,dashed:=false):
    if cam.is_position_behind(a) or cam.is_position_behind(b):
        return
    if dashed:
        draw_dashed_line(screen(a),screen(b),GOLD,2,5.0)
    else:
        draw_line(screen(a),screen(b),UI.ACCENT,2,true)

func mark(key: String,p: Vector3,label:="",dir:=Vector3.ZERO):
    if cam.is_position_behind(p):
        return
    var v := screen(p)
    marks[key] = [p,dir]
    var hot := active==key or v.distance_to(get_local_mouse_position())<10
    var r := 7 if hot else 5 if label else 4
    draw_circle(v,r+2,Color("0c233a"),true,-1,true)
    draw_circle(v,r,Color.WHITE if hot else GOLD if label else UI.ACCENT,true,-1,true)
    if label:
        var font := ThemeDB.fallback_font
        draw_string_outline(font,v+Vector2(9,-8),label,HORIZONTAL_ALIGNMENT_LEFT,-1,14,4,Color("0c233a"))
        draw_string(font,v+Vector2(9,-8),label,HORIZONTAL_ALIGNMENT_LEFT,-1,14)

func _draw():
    marks.clear()
    var obj = editor.selection.selected
    if not obj or obj.role!="target" or obj.motion.type==0:
        return
    var m: Dictionary = obj.motion
    var mid := Data.center(m,obj.position)
    var b := Data.frame(m)
    if m.type==2:
        var half := Vector3(m.width,m.depth,m.height)/2
        var corners := []
        var polygon := PackedVector2Array()
        for i in 8:
            var v := Vector3(1 if i&1 else -1,1 if i&2 else -1,1 if i&4 else -1)
            var p := mid+b*(half*v)
            corners.append(p)
            if not cam.is_position_behind(p):
                polygon.append(screen(p))
        if polygon.size()==8:
            var outline := Geometry2D.convex_hull(polygon)
            if outline.size()>=4:
                outline.resize(outline.size()-1)
                draw_colored_polygon(outline,Color("31cbff21"))
        for i in 8:
            for j in 3:
                if not i&(1<<j):
                    stroke(corners[i],corners[i|(1<<j)])
        var arm := b.x*(half.x+1.2)
        stroke(mid+b.x*half.x,mid+arm,true)
        mark("yaw",mid+arm,"转向")
        for i in 8:
            mark("c"+str(i),corners[i])
        for j in 3:
            for sign_value in [-1,1]:
                var dir: Vector3 = b[j]*sign_value
                mark("f"+str(j)+str(sign_value),mid+dir*half[j],"XYZ"[j]+("+" if sign_value>0 else "−"),dir)
    else:
        var span: Vector3 = b.x*m.length/2
        stroke(mid-span,mid+span)
        mark("A",mid-span,"起点" if m.type==3 and not m.reverse else "A")
        mark("B",mid+span,"起点" if m.type==3 and m.reverse else "B")
        var d := Data.limits(m,obj).x
        if d>0 and m.type==3:
            var forward := -b.x if m.reverse else b.x
            var prev := mid-forward*d
            var length := Data.speed(m)*Data.jump_time(m)
            for i in range(1,49):
                var t := i/48.0
                var next: Vector3 = mid+forward*(pingpong(length*t,2*d)-d)+b.z*4*m.jump*t*(1-t)
                if i%2==0:
                    stroke(prev,next,true)
                prev = next
                if i==24:
                    mark("peak",next,"顶点",b.z)
            mark("land",prev,"落点",forward)
        elif d>0:
            var pos: Vector3 = mid+b.x*d*(m.initial/50.0-1)
            if not cam.is_position_behind(pos):
                draw_arc(screen(pos),11,0,TAU,32,GOLD,2,true)
    mark("mid",mid)

func ray(p: Vector2) -> Vector3:
    return cam.project_ray_normal(p/size*Vector2(editor.view.size))

func begin(p: Vector2) -> bool:
    if actors:
        editor.flash("先复位再拖动范围，播放时可直接修改右侧参数")
        return true
    var nearest := 12.0
    for key in marks:
        var dist := screen(marks[key][0]).distance_to(p)
        if dist<nearest:
            active = key
            nearest = dist
    if active=="":
        return false
    var world: Vector3 = marks[active][0]
    axis = marks[active][1]
    var normal := cam.basis.z
    if axis!=Vector3.ZERO:
        normal = normal.slide(axis).normalized()
    var anchor = Plane(normal,world).intersects_ray(cam.position,ray(p)) if normal.length()>0.1 else null
    if anchor==null:
        active = ""
        editor.flash("请换个视角拖动")
        return true
    plane = Plane(normal,world)
    start = anchor
    editor.transformer.begin()
    cam.set_process(false)
    return true

func drag(p: Vector2):
    var hit = plane.intersects_ray(cam.position,ray(p))
    if hit==null:
        return
    var delta: Vector3 = hit-start
    var obj = editor.selection.selected
    var row: Dictionary = editor.transformer.before.duplicate(true)
    var m: Dictionary = row.motion
    var mid := Data.center(m,obj.position)
    var b := Data.frame(m)
    if active=="mid":
        Data.set_center(m,obj.position,mid+delta)
    elif active in ["A","B"]:
        var half: Vector3 = b.x*m.length/2
        if m.type==3:
            delta.y = 0
        Data.line(m,obj.position,mid-half+(delta if active=="A" else Vector3.ZERO),mid+half+(delta if active=="B" else Vector3.ZERO))
    elif active=="yaw":
        var anchor: Vector3 = b.x*(m.width/2+1.2)+delta
        m.yaw = rad_to_deg(atan2(-anchor.z,anchor.x))
    elif active=="peak":
        m.jump = clampf(m.jump+delta.dot(axis),0.01,100)
    elif active=="land":
        var d := Data.limits(m,obj).x*2
        var duration := Data.jump_time(m)
        var distance := Data.speed(m)*duration
        var sign_delta := -1 if fposmod(distance,2*d)>d else 1
        m.speed = clampf((distance+delta.dot(axis)*sign_delta)/duration,0.01,150)
        m.variable = false
    else:
        var shift := Vector3.ZERO
        for i in 3:
            if active[0]=="f" and i!=int(active[1]):
                continue
            var dir := axis if active[0]=="f" else b[i]*(1 if int(active[1])&(1<<i) else -1)
            var k: String = Data.LENGTHS[i]
            var new_size := clampf(m[k]+delta.dot(dir),0.01,1000)
            shift += dir*(new_size-m[k])/2
            m[k] = new_size
        Data.set_center(m,obj.position,mid+shift)
    if Data.issue(m,obj).is_empty():
        editor.transformer.preview(row)

func finish(cancel:=false):
    if active!="":
        active = ""
        editor.transformer.finish(cancel)
        cam.set_process(true)
