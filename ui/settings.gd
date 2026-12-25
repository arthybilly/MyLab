extends CenterContainer

const P = preload("res://ui/preferences.gd")
const TABS = ["鼠标设置","视角设置","准星设置","显示设置","音频设置","按键设置","软件更新","关于 MyLab"]
const BLUE = Color("63d2ff")
const MUTED = Color("a6bed4")
signal close_requested
signal applied(data: Dictionary)
signal audition(kind: String, data: Dictionary)
var updates := preload("res://scripts/updates.gd").new()
var settings_stack: VBoxContainer
var about_panel: VBoxContainer
var update_status: Label
var check_button: Button
var visit_button: Button
var release_notes: TextEdit
var saved := {}
var draft := {}
var nav := []
var tab := 0
var body := VBoxContainer.new()
var scroll := ScrollContainer.new()
var info := Label.new()
var note := Label.new()
var controls := {}
var marks := {}
var rows := {}
var capture := ""
var updating := false
var prompt := ConfirmationDialog.new()
var preview: Control
var view: SubViewport
var eye: Camera3D
var reticle: Control
var bg := 2
var preview_fill: ColorRect
var preview_texture: TextureRect
var title := Label.new()
var choices := ["自动"]

func box(color: Color, margin := 0, radius := 8) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = color
    style.set_corner_radius_all(radius)
    style.set_content_margin_all(margin)
    return style

func expand(c: Control):
    c.size_flags_horizontal = SIZE_EXPAND_FILL

func line(parent: Node, gap := 12) -> HBoxContainer:
    var h := HBoxContainer.new()
    parent.add_child(h)
    h.add_theme_constant_override("separation",gap)
    return h

func label(parent: Node, text: String, pixels := 16, color := Color.WHITE) -> Label:
    var l := Label.new()
    parent.add_child(l)
    l.text = text
    l.add_theme_font_size_override("font_size",pixels)
    l.modulate = color
    return l

func btn(parent: Node, text: String, action: Callable, primary := false) -> Button:
    var b := Button.new()
    parent.add_child(b)
    b.text = text
    b.custom_minimum_size.y = 36
    b.add_theme_stylebox_override("normal",box(Color("176ea1" if primary else "21374e"),6))
    b.add_theme_stylebox_override("hover",box(Color("2773a2"),6))
    b.add_theme_stylebox_override("pressed",box(Color("135985"),6))
    b.pressed.connect(action)
    return b

func _ready():
    updates.refreshed.connect(refresh_update)
    set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    var card := PanelContainer.new()
    add_child(card)
    add_child(updates)
    card.custom_minimum_size = Vector2(1000,636)
    var surface := box(Color("101d2e"),24,18)
    surface.set_border_width_all(1)
    surface.border_color = Color("334e68")
    card.add_theme_stylebox_override("panel",surface)
    var stack := VBoxContainer.new()
    card.add_child(stack)
    settings_stack = stack
    stack.add_theme_constant_override("separation",16)
    var top := line(stack)
    label(top,"游戏设置",25)
    expand(label(top,"   /    SETTINGS",13,BLUE))
    btn(top,"  ×  ",cancel).tooltip_text = "关闭设置"
    stack.add_child(HSeparator.new())
    var middle := line(stack,22)
    middle.size_flags_vertical = SIZE_EXPAND_FILL
    var rail := VBoxContainer.new()
    middle.add_child(rail)
    rail.custom_minimum_size.x = 166
    rail.add_theme_constant_override("separation",6)
    for i in TABS.size():
        var b := btn(rail,TABS[i],select_tab.bind(i))
        b.custom_minimum_size.y = 44
        nav.append(b)
    middle.add_child(VSeparator.new())
    var right := VBoxContainer.new()
    middle.add_child(right)
    expand(right)
    right.add_theme_constant_override("separation",10)
    right.add_child(title)
    title.add_theme_font_size_override("font_size",21)
    var content := line(right,16)
    content.size_flags_vertical = SIZE_EXPAND_FILL
    content.add_child(scroll)
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    expand(scroll)
    scroll.add_child(body)
    expand(body)
    body.add_theme_constant_override("separation",8)
    preview = VBoxContainer.new()
    content.add_child(preview)
    preview.custom_minimum_size.x = 220
    right.add_child(info)
    info.add_theme_font_size_override("font_size",15)
    info.modulate = BLUE
    info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    info.custom_minimum_size.y = 44
    stack.add_child(HSeparator.new())
    var footer := line(stack)
    btn(footer,"  恢复默认设置  ",reset_all)
    footer.add_child(note)
    expand(note)
    note.modulate = BLUE
    note.add_theme_font_size_override("font_size",15)
    btn(footer,"     取消     ",cancel)
    btn(footer,"   保存并应用   ",save,true)
    add_child(prompt)
    prompt.title = "尚未保存"
    prompt.dialog_text = "放弃本次修改并返回？"
    prompt.ok_button_text = "放弃修改"
    prompt.cancel_button_text = "继续编辑"
    prompt.confirmed.connect(func(): close_requested.emit())
    var screen := DisplayServer.screen_get_size(get_window().current_screen)
    for size in [Vector2i(800,450),Vector2i(1024,768),Vector2i(1280,720),Vector2i(1280,800),Vector2i(1366,768),Vector2i(1600,900),Vector2i(1920,1080),Vector2i(1920,1200),Vector2i(2560,1440),Vector2i(2560,1600),Vector2i(3840,2160),screen]:
        var name := "%d × %d" % [size.x,size.y]
        if size.x<=screen.x and size.y<=screen.y and size.x>=800 and not choices.has(name):
            choices.append(name)
    get_viewport().size_changed.connect(func():
        if is_visible_in_tree() and tab in [1,2]:
            refresh())

func open(data: Dictionary):
    saved = data.duplicate()
    draft = saved.duplicate()
    select_tab(0)

func cancel():
    if about_panel:
        close_about_panel()
        return
    commit_edit()
    if capture != "":
        capture = ""
        refresh()
    elif draft != saved:
        prompt.popup_centered()
    else:
        close_requested.emit()

func commit_edit():
    var focus := get_viewport().gui_get_focus_owner()
    if focus is LineEdit and focus.get_parent() is SpinBox:
        focus.get_parent().apply()
        focus.release_focus()

func save():
    commit_edit()
    if not P.write(draft):
        note.text = "保存失败，请检查写入权限"
        return
    applied.emit(draft.duplicate())

func reset_all():
    commit_edit()
    draft = P.DEFAULTS.duplicate()
    select_tab(tab)

func reset(k: String):
    if k=="preset":
        draft.preset = 0
        draft.fov = P.DEFAULTS.fov
        refresh()
    elif k=="fov":
        draft.preset = 0
        draft.fov = P.DEFAULTS.fov
        refresh()
    elif k=="sens" and draft.source==P.DELTA:
        change(P.DEFAULTS.delta_sens,k)
    else:
        change(P.DEFAULTS[k],k)

func row(k: String, text: String, tip: String) -> HBoxContainer:
    var h := line(body,8)
    h.custom_minimum_size.y = 40
    rows[k] = h
    marks[k] = label(h,"•",18,BLUE)
    var l := label(h,text)
    l.custom_minimum_size.x = 124 if tab==2 else 155
    l.mouse_filter = MOUSE_FILTER_STOP
    l.tooltip_text = tip
    var slot := line(h,10)
    expand(slot)
    var r := btn(h,"↺",reset.bind(k))
    r.custom_minimum_size.x = 34
    r.tooltip_text = "恢复此项默认值"
    return slot

func number(k: String, text: String, lo: float, hi: float, step: float, tip: String):
    var slot := row(k,text,tip)
    var bar := HSlider.new()
    slot.add_child(bar)
    expand(bar)
    bar.size_flags_vertical = SIZE_SHRINK_CENTER
    bar.add_theme_stylebox_override("slider",box(Color("2a425b"),3,3))
    bar.add_theme_stylebox_override("grabber_area",box(Color("35baff"),3,3))
    bar.add_theme_stylebox_override("grabber_area_highlight",box(BLUE,3,3))
    bar.min_value = lo
    bar.max_value = hi
    bar.step = step
    var spin := SpinBox.new()
    slot.add_child(spin)
    spin.custom_minimum_size.x = 108
    bar.share(spin)
    spin.get_line_edit().add_theme_stylebox_override("normal",box(Color("1e334b"),6))
    spin.update_on_text_changed = false
    spin.get_line_edit().select_all_on_focus = true
    spin.value_changed.connect(change.bind(k))
    controls[k] = spin

func pick(k: String, text: String, items: Array, tip: String):
    var field := OptionButton.new()
    row(k,text,tip).add_child(field)
    expand(field)
    for item in items:
        field.add_item(str(item))
    field.add_theme_stylebox_override("normal",box(Color("1e334b"),7))
    field.item_selected.connect(func(i): change(choices[i] if k=="resolution" else i,k))
    controls[k] = field

func toggle(k: String, text: String, tip: String):
    var check := CheckButton.new()
    row(k,text,tip).add_child(check)
    expand(check)
    check.toggled.connect(change.bind(k))
    controls[k] = check

func color_field(k: String, text: String):
    var color := ColorPickerButton.new()
    row(k,text,"点击色块，可直接输入 RGB 或十六进制颜色").add_child(color)
    expand(color)
    color.edit_alpha = false
    color.color_changed.connect(change.bind(k))
    controls[k] = color
    var palette := line(body,8)
    for c in [Color.WHITE,Color.BLACK,Color.CYAN,Color.GREEN,Color.YELLOW,Color.RED,Color.MAGENTA]:
        var b := btn(palette,"",change.bind(c,k))
        expand(b)
        b.custom_minimum_size.y = 23
        b.tooltip_text = "#" + c.to_html(false)
        for state in ["normal","hover","pressed"]:
            var swatch := box(c,0,5)
            swatch.set_border_width_all(2)
            swatch.border_color = Color.WHITE if state=="hover" else Color("354a61")
            b.add_theme_stylebox_override(state,swatch)

func select_tab(index: int):
    if about_panel:
        close_about_panel()
    commit_edit()
    tab = index
    capture = ""
    info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if tab==7 else HORIZONTAL_ALIGNMENT_LEFT
    title.text = TABS[tab]
    for i in nav.size():
        nav[i].add_theme_stylebox_override("normal",box(Color("195880" if i==tab else "142539"),6))
        nav[i].add_theme_color_override("font_color",BLUE if i==tab else MUTED)
    for container in [body,preview]:
        for child in container.get_children():
            container.remove_child(child)
            child.queue_free()
    controls.clear()
    rows.clear()
    marks.clear()
    preview.visible = tab==2
    scroll.scroll_vertical = 0
    info.text = ""
    match tab:
        0:
            pick("source","灵敏度模式",["MyLab","CS2","无畏契约","Apex Legends","三角洲行动"],"选择原游戏，再输入该游戏的腰射灵敏度。三角洲行动使用独立的腰射参数。")
            number("sens","鼠标灵敏度",0.001,1 if draft.source==0 else 20,0.001,"MyLab 为每单位鼠标位移的角度。游戏模式使用默认腰射系数。")
            number("delta_fov","三角洲游戏内 FOV",60,120,0.01,"填原游戏设置，仅参与灵敏度换算。训练视野在视角设置中修改。")
            number("mdc","屏幕距离系数",0,5,0.01,"填写三角洲行动中的屏幕距离系数，默认 1.33。")
            number("horizontal","水平倍率",0.01,5,0.001,"影响左右转动和 360° 转身距离")
            number("vertical","垂直倍率",0.01,5,0.001,"影响上下转动")
            toggle("invert","反转垂直视角","开启后向上移动鼠标会向下看")
            number("dpi","鼠标 DPI",50,64000,1,"仅用于估算转身距离，不会更改鼠标硬件")
        1:
            pick("preset","视角预设",["自定义","无畏契约 · 16:9","CS2 · 4:3 基准"],"无畏契约采用水平 103°，CS2 从 4:3 水平 90° 换算")
            pick("axis","输入方式",["水平视野","垂直视野"],"切换输入方式时保持当前视野")
            number("fov","视野角度 (°)",1,179,0.01,"按画面宽高比换算，水平范围 80° 至 110°")
            build_preview()
        2:
            pick("shape","准星类型",["圆点","十字","圆环","自定义"],"自定义模式可以组合十字、圆环和中心点")
            color_field("tint","准星颜色")
            number("opacity","透明度 (%)",0,100,1,"100 表示完全不透明，0 表示隐藏")
            number("arm","十字长度",0,30,1,"每条十字线的长度，单位为像素")
            number("weight","线条粗细",1,10,1,"十字或圆环的线宽")
            number("gap","中心间距",0,20,1,"准星中心到线条内侧的距离")
            toggle("ring","叠加圆环","自定义模式下增加圆环")
            toggle("center","中心圆点","在准星中央增加一个实心圆点")
            number("radius","圆点半径",1,15,1,"实心圆点的半径，单位为像素")
            toggle("outline","描边","在准星外沿增加对比边界")
            number("stroke","描边粗细",1,5,1,"描边宽度，单位为像素")
            color_field("edge","描边颜色")
            build_preview()
        3:
            pick("mode","显示模式",["窗口化","全屏","无边框全屏"],"全屏使用独占模式，无边框全屏使用桌面分辨率")
            pick("resolution","窗口分辨率",choices,"列出当前屏幕可容纳的常用窗口尺寸，自动沿用启动时的尺寸")
            toggle("vsync","垂直同步","同步显示器刷新，实际帧率可能低于帧率上限")
            pick("limit","训练帧率上限",["无限制","60","120","144","165","240","360","自定义"],"仅在训练时生效")
            number("cap","自定义 FPS",20,1000,1,"自定义训练帧率上限")
            pick("menu_cap","菜单帧率上限",["无限制","30","60","120"],"主菜单和暂停时的帧率上限")
            pick("aa","抗锯齿",["关闭","MSAA 2×","MSAA 4×","MSAA 8×"],"更高的采样数会增加显卡负载")
            number("brightness","场景亮度 (%)",50,150,1,"仅调整训练室的亮度")
            toggle("live_score","训练实时数据显示","限时训练中显示剩余时间、得分和命中表现。关闭后仍会结算")
            toggle("fps","显示 FPS","右上角显示每秒帧数")
            toggle("frametime","显示帧时间","显示平滑后的帧时间，单位为毫秒")
            toggle("blur","菜单背景虚化","保留菜单遮罩，可关闭背景模糊")
            info.text = "全屏使用显示器原生桌面尺寸。窗口分辨率仅对窗口化生效。"
        4:
            for pair in [["master","主音量"],["click","菜单音效"],["hit","命中音效"],["cue","开始与结束提示音"]]:
                number(pair[0],pair[1]+" (%)",0,100,1,"调节音量，设为 0 可静音")
            toggle("mute","后台静音","切换到其他窗口时静音")
            var sounds := line(body)
            for k in ["click","hit","cue"]:
                btn(sounds,{"click":"试听菜单","hit":"试听命中","cue":"试听提示"}[k],play_sample.bind(k))
            info.text = "命中音效在准星进入小球时播放。试听使用当前未保存的音量。"
        5:
            for i in P.KEYS.size():
                var k: String = P.KEYS[i]
                var name: String = ["暂停 / 继续","释放鼠标","重新开始训练","切换全屏","切换 FPS"][i]
                var b := btn(row(k,name,"点击后按下新键，Esc 取消录入"),"",listen.bind(k))
                expand(b)
                controls[k] = b
            label(body,"射击     /     鼠标左键    ·    6目标定位（固定）",15,MUTED)
            info.text = "点击按键后录入单个键盘按键。Esc 始终可以返回菜单。"
        6:
            label(body,"MyLab   V"+updates.current,22,BLUE)
            toggle("auto_update_check","启动时检查更新","启动后在后台检查 GitHub 正式版本，不会自动下载。")
            var actions := line(body)
            check_button = btn(actions,"  检查更新  ",updates.check_now,true)
            visit_button = btn(actions,"  前往 GitHub 下载  ",updates.visit)
            update_status = label(body,"",16)
            update_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
            release_notes = TextEdit.new()
            body.add_child(release_notes)
            release_notes.editable = false
            release_notes.add_theme_color_override("font_readonly_color",Color("d8e7f5"))
            release_notes.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
            release_notes.custom_minimum_size.y = 174
            release_notes.add_theme_font_size_override("font_size",16)
            info.text = "发布仓库   "+updates.repo+"     /     手动下载安装，检查更新不会上传成绩或地图。"
            refresh_update()
        7:
            build_about()
    refresh()

func refresh_update():
    if tab!=6 or not is_instance_valid(check_button):
        return
    check_button.disabled = updates.busy or not updates.configured()
    check_button.text = "  检查中…  " if updates.busy else "  检查更新  "
    update_status.text = updates.status
    visit_button.visible = updates.tag!="" and not updates.busy
    release_notes.visible = visit_button.visible
    release_notes.text = updates.notes if updates.notes else "本次发布未附更新说明。"

func play_sample(k: String):
    audition.emit(k,draft)

func listen(k: String):
    capture = k
    refresh()

func bind_event(event: InputEventKey):
    if event.pressed and not event.echo:
        var k := capture
        capture = ""
        if event.keycode != KEY_ESCAPE and event.keycode != 0:
            change(event.keycode,k)
        else:
            refresh()

func aspect() -> float:
    return P.aspect(draft,get_viewport())

func change(value, k: String):
    if updating:
        return
    if k in P.KEYS:
        for other in P.KEYS:
            if other != k and draft[other]==value:
                refresh()
                note.text = P.key_name(value)+" 已被占用，请先更改原绑定"
                return
    if k=="fov":
        value = clampf(P.convert(value,aspect()) if draft.axis==1 else value,P.FOV_MIN,P.FOV_MAX)
        draft.preset = 0
    if typeof(P.DEFAULTS[k])==TYPE_INT:
        value = int(value)
    if k=="source" and value!=draft.source:
        if value==P.DELTA:
            draft.sens = draft.delta_sens
        elif draft.source==P.DELTA:
            draft.sens = draft.other_sens
        draft.sens = clampf(draft.sens,0.1 if value==P.DELTA else 0.001,1.0 if value==0 else (50.0 if value==P.DELTA else 20.0))
        draft.horizontal = minf(draft.horizontal,6.0 if value==P.DELTA else 5.0)
    draft[k] = value
    if k in ["sens","source"]:
        draft["delta_sens" if draft.source==P.DELTA else "other_sens"] = draft.sens
    if k in ["preset","mode","resolution"] and draft.preset!=0:
        draft.fov = 103.0 if draft.preset==1 else clampf(P.convert(90,aspect()*0.75),P.FOV_MIN,P.FOV_MAX)
    refresh()

func refresh():
    if draft.is_empty() or updating:
        return
    updating = true
    var ratio := aspect()
    if tab==1 and draft.preset==2:
        draft.fov = clampf(P.convert(90,ratio*0.75),P.FOV_MIN,P.FOV_MAX)
    var vf := P.convert(draft.fov,1.0/ratio)
    for k in controls:
        var c = controls[k]
        var v = draft[k]
        marks[k].modulate.a = 0 if v == saved[k] else 1
        if c is SpinBox:
            if k=="sens":
                c.min_value = 0.1 if draft.source==P.DELTA else 0.001
                c.max_value = 1 if draft.source==0 else (50 if draft.source==P.DELTA else 20)
            if k=="horizontal":
                c.max_value = 6 if draft.source==P.DELTA else 5
            if k=="fov":
                c.min_value = P.FOV_MIN if draft.axis==0 else P.convert(P.FOV_MIN,1.0/ratio)
                c.max_value = P.FOV_MAX if draft.axis==0 else P.convert(P.FOV_MAX,1.0/ratio)
                v = draft.fov if draft.axis==0 else vf
            c.value = v
        elif c is ColorPickerButton:
            c.color = v
        elif c is CheckButton:
            c.button_pressed = v
            c.text = "开启" if v else "关闭"
        elif c is OptionButton:
            c.select(maxi(0,choices.find(v)) if k=="resolution" else v)
        else:
            c.text = "请按下新键…" if capture==k else P.key_name(v)
    note.text = "•  有未保存的修改" if draft!=saved else ""
    body.add_theme_constant_override("separation",3 if tab==0 and draft.source==P.DELTA else (13 if tab==7 else 8))
    if tab==0:
        rows.delta_fov.visible = draft.source==P.DELTA
        rows.mdc.visible = draft.source==P.DELTA
        var yaw := P.sensitivity(draft)
        info.text = "MyLab 灵敏度   %.6f      /      水平转身距离   %.2f cm / 360°\n按默认腰射系数估算，不含开镜倍率或系统加速。" % [yaw,914.4/(draft.dpi*yaw*draft.horizontal)]
        if draft.source==P.DELTA:
            info.text = info.text.split("\n")[0]+"\n三角洲 PC 腰射估算 · 16:9 基准，不含开镜、载具或系统加速。"
    elif tab==1:
        info.text = "水平  %.2f°      /      垂直  %.2f°      /      宽高比  %.3f" % [draft.fov,vf,ratio]
    elif tab==2:
        rows.arm.visible = draft.shape in [1,3]
        rows.weight.visible = draft.shape!=0
        rows.gap.visible = draft.shape!=0
        rows.ring.visible = draft.shape==3
        rows.center.visible = draft.shape!=0
        rows.radius.visible = draft.shape==0 or draft.center
        rows.stroke.visible = draft.outline
        rows.edge.visible = draft.outline
        rows.edge.get_parent().get_child(rows.edge.get_index()+1).visible = draft.outline
        info.text = "右侧实时预览。向下滚动可调整描边与颜色。"
    elif tab==3:
        rows.cap.visible = draft.limit==7
        rows.resolution.visible = draft.mode==0
    if tab in [1,2]:
        update_preview()
    updating = false

func build_preview():
    label(preview,"实时预览",15,MUTED)
    preview_fill = ColorRect.new()
    if tab==1:
        body.add_child(preview_fill)
    else:
        preview.add_child(preview_fill)
    preview_fill.custom_minimum_size = Vector2(220,212 if tab==1 else 180)
    preview_texture = TextureRect.new()
    preview_fill.add_child(preview_texture)
    preview_texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    preview_texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    preview_texture.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    view = SubViewport.new()
    preview_fill.add_child(view)
    view.world_3d = get_viewport().world_3d
    view.render_target_update_mode = SubViewport.UPDATE_DISABLED
    eye = Camera3D.new()
    view.add_child(eye)
    eye.position = Vector3(0,1.7,7)
    eye.keep_aspect = Camera3D.KEEP_WIDTH
    preview_texture.texture = view.get_texture()
    reticle = preload("res://ui/crosshair.gd").new()
    preview_fill.add_child(reticle)
    reticle.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    reticle.mouse_filter = MOUSE_FILTER_IGNORE
    if tab==2:
        var picker := OptionButton.new()
        preview.add_child(picker)
        for name in ["深色","浅色","训练室"]:
            picker.add_item(name)
        picker.select(bg)
        picker.item_selected.connect(func(i):
            bg = i
            update_preview())

func update_preview():
    var room := tab==1 or bg==2
    preview_fill.color = Color("e4e8ed") if not room and bg==1 else Color("081423")
    preview_texture.visible = room
    var pixels := 800 if tab==1 else 440
    view.size = Vector2i(pixels,clampi(roundi(pixels/maxf(0.3,aspect())),64,2048))
    eye.fov = draft.fov
    if room:
        view.render_target_update_mode = SubViewport.UPDATE_ONCE
    reticle.configure(draft)
    reticle.visible = tab==2






func build_about():
    var logo := TextureRect.new()
    body.add_child(logo)
    logo.texture = preload("res://branding/MyLab.png")
    logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    logo.custom_minimum_size.y = 82
    var brand := label(body,"MyLab",32)
    brand.add_theme_font_override("font",preload("res://ui/brand.tres"))
    brand.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    label(body,"FPS AIM TRAINER     /     V"+updates.current,14,BLUE).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    label(body,"自由搭建训练场景，定制目标运动，记录每一次进步。",16).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    body.add_child(HSeparator.new())
    var engine := Engine.get_version_info()
    var meta := line(body,18)
    meta.alignment = BoxContainer.ALIGNMENT_CENTER
    label(meta,"开发者   瞄准的男人",16)
    label(meta,"Godot Engine  %d.%d"%[engine.major,engine.minor],16,MUTED)
    label(meta,"免费使用 · 计划开源",16,MUTED)
    var links := line(body,8)
    links.alignment = BoxContainer.ALIGNMENT_CENTER
    var project := btn(links,"  项目主页  ",func(): pass)
    project.disabled = true
    project.tooltip_text = "待公开发布   github.com/"+updates.repo
    var license_button := btn(links,"  开源许可证  ",func(): pass)
    license_button.disabled = true
    license_button.tooltip_text = "MyLab 的许可证将在正式发布前确定"
    btn(links,"  第三方组件声明  ",show_notices)
    btn(links,"  支持开发者  ",show_support,true)
    label(body,"github.com/"+updates.repo+"   ·   项目尚未公开发布",14,MUTED).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    info.text = "献给每一位热爱 FPS 的玩家。"

func open_about_panel(heading: String):
    settings_stack.hide()
    about_panel = VBoxContainer.new()
    settings_stack.get_parent().add_child(about_panel)
    about_panel.add_theme_constant_override("separation",14)
    var top := line(about_panel)
    expand(label(top,heading,24))
    btn(top,"  返回关于页  ",close_about_panel).grab_focus()
    about_panel.add_child(HSeparator.new())

func close_about_panel():
    about_panel.hide()
    about_panel.queue_free()
    about_panel = null
    settings_stack.show()

func show_support():
    open_about_panel("支持开发者")
    var content := line(about_panel,28)
    content.size_flags_vertical = SIZE_EXPAND_FILL
    content.alignment = BoxContainer.ALIGNMENT_CENTER
    var image := TextureRect.new()
    content.add_child(image)
    image.texture = load("res://branding/support.png")
    image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    image.custom_minimum_size.x = 480
    var text := VBoxContainer.new()
    content.add_child(text)
    text.alignment = BoxContainer.ALIGNMENT_CENTER
    text.add_theme_constant_override("separation",16)
    label(text,"感谢你的支持！",28)
    label(text,"如果 MyLab 帮到了你，欢迎请我喝杯咖啡。",17)
    label(text,"使用微信扫一扫，核对收款昵称「白鱼」。",17,BLUE)
    label(text,"赞赏完全自愿，金额自定。\n无论是否赞赏，所有训练功能都免费开放。",16,MUTED)
    label(text,"—— 瞄准的男人",16).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

func show_notices():
    open_about_panel("Godot 引擎与第三方组件声明")
    var lines := PackedStringArray(["Godot Engine",Engine.get_license_text()])
    for item in Engine.get_copyright_info():
        lines.append(item.name)
        for part in item.parts:
            lines.append("\n".join(part.files))
            lines.append("\n".join(part.copyright))
            lines.append(part.license)
    var licenses := Engine.get_license_info()
    for key in licenses:
        lines.append(key)
        lines.append(licenses[key])
    var viewer := TextEdit.new()
    about_panel.add_child(viewer)
    viewer.size_flags_vertical = SIZE_EXPAND_FILL
    viewer.editable = false
    viewer.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
    viewer.add_theme_color_override("font_readonly_color",Color("d8e7f5"))
    viewer.add_theme_font_size_override("font_size",15)
    viewer.text = "\n\n".join(lines)
