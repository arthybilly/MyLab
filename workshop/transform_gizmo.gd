extends Control

const Coords = preload("res://workshop/coordinates.gd")
const Item = preload("res://workshop/scene_object.gd")
const Snap = preload("res://workshop/snap_settings.gd")
const COLORS = [Color("ff5c65"),Color("52e497"),Color("479fff"),Color("eeeeff")]
const GOLD = Color("ffdc57")
var editor
var mode := 0
var local_axes := false
var stretch := true
var labels := true
var center: Vector2
var dirs := [Vector2.ZERO,Vector2.ZERO,Vector2.ZERO]
var axes := Basis.IDENTITY
var pixels := 1.0
var hot := -1
var active := -1
var start: Vector2
var anchor: Vector2
var initial: Basis
var frozen: Basis
var rays: Array
var unit: float
var angle := 0.0
var previous_angle := 0.0
var start_angle := 0.0
var ring_u: Vector2
var ring_v: Vector2
var edge_on := false
var hint := ""
var screen_ring := []


func project(p: Vector3) -> Vector2:
    return editor.camera.unproject_position(p)*size/Vector2(editor.view.size)

func screen(v: Vector3) -> Vector2:
    var relative: Vector3 = editor.camera.basis.inverse()*v
    return Vector2(relative.x,-relative.y)

func prepare() -> bool:
    var obj: Item = editor.selection.selected
    if not obj or (mode==3 and obj.role=="spawn") or not mode or editor.camera.is_position_behind(obj.position) or size.y<1:
        return false
    center = project(obj.position)
    axes = (obj.orientation() if local_axes or mode==3 else Basis.IDENTITY)*Coords.FRAME
    var depth: float = -editor.camera.basis.z.dot(obj.position-editor.camera.position)
    pixels = size.y/(2*maxf(depth,0.01)*tan(deg_to_rad(editor.camera.fov/2)))
    for i in 3:
        dirs[i] = (project(obj.position+axes[i]*depth*0.001)-center)/(pixels*depth*0.001)
    if mode==2:
        screen_ring.clear()
        for i in 4:
            var points := PackedVector2Array()
            for j in 97:
                points.append(center+ring_vector(i,TAU*j/96))
            screen_ring.append(points)
    return true

func ring_vector(i: int,a: float) -> Vector2:
    if i==3:
        return Vector2(cos(a),sin(a))*94
    return screen(axes[(i+1)%3]*cos(a)+axes[(i+2)%3]*sin(a))*77

func plane(i: int) -> PackedVector2Array:
    var a: Vector2 = dirs[(i+1)%3]
    var b: Vector2 = dirs[(i+2)%3]
    return PackedVector2Array([center+(a+b)*19,center+a*40+b*19,center+(a+b)*40,center+b*40+a*19])

func axis_tip(i: int) -> Vector2:
    return center+dirs[i%3]*(88 if i<3 else -88)

func pick(p: Vector2) -> int:
    if not prepare():
        return -1
    var best := 8.0
    var id := -1
    if mode==2:
        for i in 4:
            var path: PackedVector2Array = screen_ring[i]
            for j in 96:
                var distance := p.distance_to(Geometry2D.get_closest_point_to_segment(p,path[j],path[j+1]))
                if distance<best:
                    best = distance
                    id = i
        return id
    if p.distance_to(center)<10:
        return 9
    if mode==1:
        for i in 3:
            if Geometry2D.is_point_in_polygon(p,plane(i)):
                return i+3
    for i in (6 if mode==3 else 3):
        if mode==3 and editor.selection.selected.dimensions[Coords.COMPONENT[i%3]]==0:
            continue
        var end := axis_tip(i)
        if end.distance_to(center)<14:
            continue
        var dist := p.distance_to(Geometry2D.get_closest_point_to_segment(p,center,end))
        if dist<best:
            best = dist
            id = i
    return id

func ink(i: int) -> Color:
    if i==active or (active<0 and hot==i):
        return GOLD
    var c: Color = COLORS[3 if i==9 or (mode==2 and i==3) else i%3]
    return Color(c,0.38) if active>=0 else c

func stroke(points: PackedVector2Array,c: Color,width:=2.6):
    draw_polyline(points,Color("0a162680"),width+2,true)
    draw_polyline(points,c,width,true)

func _draw():
    if not prepare():
        return
    if mode==3 and labels:
        dimensions(editor.selection.selected)
    if mode==2:
        for i in 4:
            stroke(screen_ring[i],ink(i),2.0 if i==3 else 3.0)
        if active>=0 and absf(angle)>0.001:
            var sweep := clampf(angle,-TAU,TAU)
            var first := anchor+ring_u*cos(start_angle)+ring_v*sin(start_angle)
            var last := first
            for step in range(1,49):
                var a := start_angle+sweep*step/48
                var p := anchor+ring_u*cos(a)+ring_v*sin(a)
                if not edge_on and absf((last-anchor).cross(p-anchor))>0.01:
                    draw_colored_polygon(PackedVector2Array([anchor,last,p]),Color("ffda503d"))
                draw_line(last,p,GOLD,3,true)
                last = p
            draw_line(anchor,first,GOLD,1.6,true)
            draw_line(anchor,last,GOLD,1.6,true)
    else:
        if mode==1:
            for i in 3:
                var polygon := plane(i)
                var fill: Color = COLORS[(i+1)%3].lerp(COLORS[(i+2)%3],0.5)
                if hot==i+3 or active==i+3:
                    fill = GOLD
                if absf((polygon[1]-polygon[0]).cross(polygon[3]-polygon[0]))>2:
                    draw_colored_polygon(polygon,Color(fill,0.58))
                    polygon.append(polygon[0])
                    draw_polyline(polygon,fill,1.4,true)
        for i in (6 if mode==3 else 3):
            if mode==3 and editor.selection.selected.dimensions[Coords.COMPONENT[i%3]]==0:
                continue
            var tip := axis_tip(i)
            if tip.distance_to(center)<14:
                continue
            var dir := center.direction_to(tip)
            stroke(PackedVector2Array([center,tip]),ink(i),3)
            if mode==1:
                var wing := dir.orthogonal()*6
                draw_colored_polygon(PackedVector2Array([tip+dir*4,tip-dir*12+wing,tip-dir*12-wing]),ink(i))
            else:
                draw_rect(Rect2(tip-Vector2.ONE*6,Vector2.ONE*12),ink(i))
            if i<3:
                caption(tip+dir*18,"XYZ"[i],ink(i))
        draw_rect(Rect2(center-Vector2.ONE*7,Vector2.ONE*14),Color("102132"))
        draw_rect(Rect2(center-Vector2.ONE*6,Vector2.ONE*12),ink(9))
    if active>=0:
        caption(Vector2(size.x/2,26),hint,GOLD)

func caption(p: Vector2, text: String, tint: Color):
    var font := get_theme_default_font()
    var w := font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+10
    draw_rect(Rect2(p-Vector2(w/2,10),Vector2(w,20)),Color("09182be3"))
    draw_string(font,p+Vector2(-w/2,5),text,HORIZONTAL_ALIGNMENT_CENTER,w,14,tint)

func dimensions(obj: Item):
    var extent := Coords.dimensions(obj.dimensions)
    var used := []
    for i in 3:
        if extent[i]==0:
            continue
        var best := -1.0
        var left: Vector2
        var right: Vector2
        var label: Vector2
        for signs in [Vector2(1,1),Vector2(1,-1),Vector2(-1,1),Vector2(-1,-1)]:
            var j := (i+1)%3
            var k := (i+2)%3
            var midpoint: Vector3 = obj.position+(axes[j]*extent[j]*signs.x+axes[k]*extent[k]*signs.y)/2
            var half := axes[i]*extent[i]*0.5
            if editor.camera.is_position_behind(midpoint-half) or editor.camera.is_position_behind(midpoint+half):
                continue
            var a := project(midpoint-half)
            var b := project(midpoint+half)
            var out := center.direction_to((a+b)/2)
            var marker := (a+b)/2+out*35
            var score := marker.distance_to(center)
            for prior in used:
                if marker.distance_to(prior)<75:
                    score = 0
            if score>best:
                best = score
                left = a+out*18
                right = b+out*18
                label = marker
        if best<0:
            continue
        var clamped := Vector2(58,size.y-18-24*i)
        var dir := center.direction_to(label)
        for distance in [0,25,50,80,110,145]:
            var candidate: Vector2 = label+dir*distance
            if candidate.distance_to(center)<128 or not Rect2(Vector2(55,18),size-Vector2(110,36)).has_point(candidate):
                continue
            var blocked := false
            for prior in used:
                if absf(prior.x-candidate.x)<105 and absf(prior.y-candidate.y)<26:
                    blocked = true
            for j in 3:
                var tip := axis_tip(j)
                if Rect2(candidate-Vector2(66,24),Vector2(132,48)).has_point(tip+center.direction_to(tip)*18):
                    blocked = true
            if not blocked:
                clamped = candidate
                break
        used.append(clamped)
        if clamped.x>59:
            draw_line((left+right)/2,clamped,Color(COLORS[i],0.75),1.0,true)
        draw_line(left,right,COLORS[i],1.4,true)
        for end in [left,right]:
            draw_circle(end,3,COLORS[i])
        caption(clamped,"%s %.3f m"%["XYZ"[i],extent[i]],COLORS[i])

func begin(p: Vector2,copy: bool) -> bool:
    active = pick(p)
    if active<0:
        return false
    editor.camera.set_process(false)
    editor.selection.hover(null)
    editor.transformer.begin(copy and mode==1 and editor.selection.selected.role!="spawn")
    start = p
    anchor = center
    initial = editor.selection.selected.orientation()
    frozen = axes
    rays = dirs.duplicate()
    unit = pixels
    angle = 0
    if mode==2:
        ring_u = ring_vector(active,0)
        ring_v = ring_vector(active,PI/2)
        edge_on = absf(ring_u.cross(ring_v))<450
        start_angle = pointer_angle(start)
        previous_angle = start_angle
    hint = ["","移动","旋转","缩放"][mode]
    return true

func pointer_angle(p: Vector2) -> float:
    var delta := p-anchor
    if edge_on:
        return delta.dot(ring_u if ring_u.length()>ring_v.length() else ring_v)/6000
    var det := ring_u.cross(ring_v)
    return atan2(ring_u.cross(delta)/det,delta.cross(ring_v)/det)

func drag(p: Vector2, invert: bool):
    var obj: Item = editor.transformer.target
    var row: Dictionary = editor.transformer.before.duplicate(true)
    var delta := p-start
    var offset := Vector3.ZERO
    var index: int = [0,editor.ghost.step_index,editor.rotate_snap.selected,editor.size_snap.selected][mode]
    var i := active%3
    var axis: Vector2 = rays[i]
    var amount := delta.dot(axis)/maxf(0.0001,axis.length_squared())/unit
    if mode==1:
        if active==9:
            offset = editor.camera.basis.x*Snap.apply(delta.x/unit,1,index,invert)-editor.camera.basis.y*Snap.apply(delta.y/unit,1,index,invert)
        elif active<3:
            offset = frozen[i]*Snap.apply(amount,1,index,invert)
        else:
            var j := (i+1)%3
            var k := (i+2)%3
            var det: float = rays[j].cross(rays[k])*unit
            if absf(det)<0.0001:
                return
            offset = frozen[j]*Snap.apply(delta.cross(rays[k])/det,1,index,invert)+frozen[k]*Snap.apply(rays[j].cross(delta)/det,1,index,invert)
        row.pos = Item.values(Item.vec(row.pos)+offset)
        hint = "Δ  %.3f   %.3f   %.3f m"%[offset.x,-offset.z,offset.y]
    elif mode==2:
        var current := pointer_angle(p)
        angle += wrapf(current-previous_angle,-PI,PI)
        previous_angle = current
        var normal: Vector3 = -editor.camera.basis.z if active==3 else frozen[i]
        var degrees := Snap.apply(rad_to_deg(angle),2,index,invert)
        row.angles = Item.values((Basis(normal,deg_to_rad(degrees))*initial).get_euler()*180.0/PI) if degrees!=0 else editor.transformer.before.angles
        hint = ("视角轴   Δ %+.2f°"%degrees) if active==3 else "%s  %.2f°   Δ %+.2f°"%["XYZ"[active],editor.transformer.before.angles[Coords.COMPONENT[i]]*Coords.SIGN[i],degrees]
    else:
        var old := Item.vec(row.size)
        i = Coords.COMPONENT[i]
        var sign_axis := 1 if active<3 else -1
        var grow_by := amount*sign_axis*(1 if stretch else 2)
        if active==9:
            i = old.max_axis_index()
            grow_by = (delta.x-delta.y)*old[i]/130.0
        var value := maxf(Item.MIN_SIZE,old[i]+Snap.apply(grow_by,3,index,invert))
        if obj.kind==7 and not obj.locked and active!=9:
            value = minf(value,(old.x-0.0011)/2) if i==1 else maxf(value,old.y*2+0.0011)
        var d := obj.resized(old,i,value,active==9)
        row.size = Item.values(d)
        if stretch and active!=9:
            row.pos = Item.values(Item.vec(row.pos)+initial[i]*(d[i]-old[i])*sign_axis*Coords.SIGN[i]*0.5)
        hint = "%.3f × %.3f × %.3f m"%[d.x,d.z,d.y]
    editor.transformer.preview(row)

func finish(cancel:=false):
    if active>=0:
        active = -1
        hot = -1
        editor.camera.set_process(true)
        editor.transformer.finish(cancel)
