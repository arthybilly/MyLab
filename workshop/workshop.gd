extends Control

signal delete_requested(entry: Dictionary)
signal leave
signal test_requested(data: Dictionary)
const UI = preload("res://workshop/widgets.gd")
const Templates = preload("res://workshop/templates.gd")
const Editor = preload("res://workshop/editor.tscn")
var editor


func _ready():
    set_anchors_and_offsets_preset(PRESET_FULL_RECT)

func clear():
    for child in get_children():
        remove_child(child)
        child.queue_free()
    editor = null

func back():
    if editor:
        editor.escape()
    else:
        leave.emit()

func browse():
    clear()
    var root := UI.panel(self,Color("0b1829"),36)
    root.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    var content := UI.box(root,false,22)
    var bar := UI.box(content,true,18)
    UI.button(bar,"‹  返回",back)
    UI.grow(UI.label(bar,"创意工坊",28))
    UI.label(bar,"MYLAB    /    WORKSHOP",14,UI.ACCENT)
    content.add_child(HSeparator.new())
    UI.label(content,"新建默认训练室     X 60 m    ×    Y 60 m    ×    Z 40 m（高度）",16,UI.MUTED)
    var projects := preload("res://workshop/project_store.gd").projects()
    UI.label(content,"我的项目   "+str(projects.size()),18,UI.ACCENT)
    if projects:
        UI.button(bar,"＋  新建项目",open.bind(1),true)
        var scroll := ScrollContainer.new()
        content.add_child(scroll)
        UI.grow(scroll)
        var list := UI.box(scroll,false,12)
        list.size_flags_horizontal = SIZE_EXPAND_FILL
        for entry in projects:
            var row := UI.box(UI.panel(list,Color("162a41"),12,9),true,16)
            var art := Control.new()
            row.add_child(art)
            art.custom_minimum_size = Vector2(114,84)
            art.draw.connect(draw_template.bind(art,entry.template))
            var info := UI.box(row)
            UI.grow(info)
            var title := UI.label(info,entry.title,19)
            title.clip_text = true
            title.tooltip_text = entry.title
            var stamp := Time.get_datetime_string_from_unix_time(entry.time+Time.get_time_zone_from_system().bias*60,true).left(16)
            UI.label(info,Templates.TITLES[entry.template]+"   /   %d 个物体   /   "%entry.count+stamp+("   /   使用备份" if entry.backup else ""),15,UI.MUTED)
            var edit := UI.button(row,"打开项目",reopen.bind(entry.id),true)
            edit.disabled = not entry.valid
            edit.size_flags_vertical = SIZE_SHRINK_CENTER
            var remove := UI.danger(UI.button(row,"删除",delete_requested.emit.bind(entry)))
            remove.size_flags_vertical = SIZE_SHRINK_CENTER
            remove.tooltip_text = "永久删除  ·  "+entry.title
        return
    var center := CenterContainer.new()
    content.add_child(center)
    UI.grow(center)
    var group := UI.box(center,false,17)
    var art := Control.new()
    group.add_child(art)
    art.custom_minimum_size = Vector2(280,146)
    art.draw.connect(draw_template.bind(art,1))
    UI.label(group,"还没有自定义项目",22).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    UI.button(group,"＋  新建项目",open.bind(1),true)

func reopen(id: String):
    var data := preload("res://workshop/project_store.gd").read(id)
    if data:
        open(int(data.template),id,data)
    else:
        browse()

func open(index: int,id:="",data:={}):
    clear()
    editor = Editor.instantiate()
    editor.template = index
    editor.project_id = id
    editor.loaded = data
    editor.leave.connect(browse)
    editor.test_requested.connect(test_requested.emit)
    add_child(editor)

func draw_template(c: Control, index: int):
    var origin := c.size*0.5 + Vector2(0,17 if index==1 else 0)
    var s := minf(c.size.x/2.35,c.size.y/1.85)
    var a := Vector2(s*0.54,s*0.27)
    var b := Vector2(-a.x,a.y)
    var h := Vector2(0,-0.64*s)
    var p := origin-a-b
    if index==1:
        c.draw_colored_polygon([p,p+2*a,p+2*a+h,p+h],Color("26567b"))
        c.draw_colored_polygon([p,p+2*b,p+2*b+h,p+h],Color("3382aa"))
        c.draw_polyline([p+2*b+h,p+h,p+2*a+h],UI.ACCENT,2,true)
        c.draw_line(p,p+h,UI.ACCENT,1.5,true)
    elif index==2:
        c.draw_colored_polygon([p+2*a,p+2*a+2*b,p+2*b,p+2*b-h*0.17,p+2*b+2*a-h*0.17,p+2*a-h*0.17],Color("24769b"))
    c.draw_colored_polygon([p,p+2*a,p+2*a+2*b,p+2*b],Color("214667" if index else "15283c"))
    for j in 9:
        var t := j*0.25
        var tint := UI.ACCENT if j in [0,8] else Color("5493b8")
        c.draw_line(p+a*t,p+a*t+b*2,tint,1,true)
        c.draw_line(p+b*t,p+b*t+a*2,tint,1,true)
