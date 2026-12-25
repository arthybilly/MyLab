extends VBoxContainer

const UI = preload("res://workshop/widgets.gd")
const Coords = preload("res://workshop/coordinates.gd")
const Factory = preload("res://workshop/geometry_factory.gd")

const Item = preload("res://workshop/scene_object.gd")
const AXES = [Color("ff9095"),Color("71e4ae"),Color("80c2ff")]
var editor
var item: Item
var inputs := {}
var lock: Button
var picker: ColorPickerButton
var scrub := ""
var start_x := 0.0
var original := 0.0
var editing := ""
var updating := false
var form
var motion_form
var motion_button
var color_open := false

func show_object(obj, owner_editor):
    updating = true
    editor = owner_editor
    item = obj
    editing = ""
    inputs.clear()
    form = null
    motion_form = null
    motion_button = null
    color_open = false
    for node in get_children():
        remove_child(node)
        node.queue_free()
    updating = false
    UI.label(self,"属性检查器",18)
    if not obj:
        UI.grow(UI.label(self,"未选择对象",15,UI.MUTED)).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        add_child(HSeparator.new())
        UI.label(self,"视口操作",16,UI.ACCENT)
        for line in ["WASD   水平移动","右键拖动   转向","Q / E   下降 / 上升","Shift / Ctrl   加速 / 慢速","右键 + 滚轮   调速","中键   平移","Alt + 左键   环绕","滚轮   推近 / 拉远","Home   重置视角"]:
            UI.label(self,line,14,UI.MUTED)
        return
    var head := UI.box(self,true,4)
    var name_label := UI.label(head,obj.title,16,UI.ACCENT)
    UI.grow(name_label)
    name_label.clip_text = true
    name_label.tooltip_text = obj.title
    compact(head,"改名",editor.rename_selected)
    var transforms: Control = self
    if obj.role=="target":
        get_parent().scroll_vertical = 0
        if editor.motion_view.visible:
            compact(self,"‹  返回目标属性",editor.set_tool.bind(0))
            motion_form = preload("res://workshop/motion_form.gd").new()
            add_child(motion_form)
            motion_form.setup(editor,obj)
            return
        motion_button = compact(self,"运动设置",editor.set_tool.bind(4))
        transforms = VBoxContainer.new()
        var fold := UI.button(self,"▸  变换与尺寸",toggle_transforms.bind(transforms))
        fold.alignment = HORIZONTAL_ALIGNMENT_LEFT
        fold.add_theme_font_size_override("font_size",14)
        add_child(transforms)
        transforms.hide()
    if obj.role!="geometry":
        UI.label(self,"玩家出生点" if obj.role=="spawn" else "球形目标" if obj.kind==1 else "胶囊目标",14,UI.ACCENT)
        form = preload("res://workshop/rules_form.gd").new()
        add_child(form)
        form.setup(obj.rules,editor.training)
        form.changed.connect(update_rules)
    for group in ["pos","angles","size"]:
        if obj.role=="spawn" and group=="size":
            break
        var bar := UI.box(transforms,true,4)
        UI.grow(UI.label(bar,{"pos":"位置   m","angles":"旋转   °","size":"尺寸   m"}[group],14,UI.MUTED))
        if group=="size":
            lock = compact(bar,"比例",toggle_lock)
        compact(bar,"重置",reset_group.bind(group))
        var row := UI.box(transforms,true,4)
        for i in 3:
            if obj.role=="spawn" and group=="angles" and i==1:
                continue
            if group=="size":
                if obj.kind==6 and i==2 or obj.kind in [2,3,4,7] and i==1:
                    continue
            var text := "XYZ"[i]
            if group=="size" and obj.kind in [2,3,4,7]:
                text = (["外径","内径"] if obj.kind==7 else ["直径","高度"])[Coords.COMPONENT[i]]
            field(row,group+str(i),text,AXES[i])
        if group=="angles" and obj.role!="spawn":
            var turns := UI.box(transforms,true,2)
            for i in 3:
                for direction in [-1,1]:
                    var b: Button = compact(turns,"XYZ"[i]+("−" if direction<0 else "+"),editor.transformer.rotate.bind(Coords.COMPONENT[i],direction*90*Coords.SIGN[i]))
                    b.tooltip_text = "%s 轴  %+d°"%["XYZ"[i],direction*90]
                    b.add_theme_color_override("font_color",AXES[i])
    if obj.role=="spawn":
        compact(self,"删除出生点",editor.delete_selected)
        sync()
        return
    var scale_line := UI.box(transforms,true,5)
    field(scale_line,"percent0","等比调整 %",UI.MUTED)
    var paint_row := UI.box(self,true)
    if obj.role=="target":
        move_child(paint_row,form.get_index())
    UI.label(paint_row,"默认颜色" if obj.role=="target" else "颜色",14,UI.MUTED)
    picker = ColorPickerButton.new()
    paint_row.add_child(picker)
    UI.grow(picker)
    picker.custom_minimum_size.y = 28
    picker.edit_alpha = false
    picker.picker_created.connect(func(): picker.get_picker().presets_visible = false)
    picker.pressed.connect(begin_color)
    picker.color_changed.connect(preview_color)
    picker.popup_closed.connect(end_color)
    compact(paint_row,"默认",reset_color)
    var actions := UI.box(self,true,5)
    compact(actions,"聚焦 F",editor.focus_selected)
    compact(actions,"贴地",editor.transformer.drop)
    compact(actions,"删除",editor.delete_selected)
    sync()

func toggle_transforms(box):
    box.visible = not box.visible
    get_child(box.get_index()-1).text = ("▾" if box.visible else "▸")+"  变换与尺寸"

func compact(parent,text,action):
    var b := UI.button(parent,text,action)
    b.add_theme_font_size_override("font_size",13)
    for state in ["normal","hover","pressed"]:
        b.get_theme_stylebox(state).set_content_margin_all(4)
    b.size_flags_horizontal = SIZE_EXPAND_FILL
    return b

func field(row,key: String,text,tint):
    var cell := UI.box(row,true,2)
    cell.size_flags_horizontal = SIZE_EXPAND_FILL
    var axis := UI.label(cell,text,13,tint)
    axis.mouse_filter = MOUSE_FILTER_STOP
    axis.mouse_default_cursor_shape = CURSOR_HSIZE
    axis.tooltip_text = "横拖调整   Shift 精细   Ctrl 快速"
    axis.gui_input.connect(start_scrub.bind(key,axis))
    var line := LineEdit.new()
    cell.add_child(line)
    line.alignment = HORIZONTAL_ALIGNMENT_CENTER
    line.size_flags_horizontal = SIZE_EXPAND_FILL
    line.add_theme_font_size_override("font_size",13)
    line.add_theme_stylebox_override("normal",UI.skin(Color("0b1929"),4,4))
    line.set("custom_minimum_size",Vector2(35,28))
    line.select_all_on_focus = true
    line.context_menu_enabled = true
    line.max_length = 18
    line.set("expand_to_text_length",false)
    line.add_theme_constant_override("minimum_character_width",1)
    inputs[key] = line
    line.focus_entered.connect(func(): editing = key)
    line.focus_exited.connect(submit.bind(key))
    line.text_submitted.connect(func(_text): line.release_focus())

func value(key: String,row: Dictionary) -> float:
    var axis := key.right(1).to_int()
    var group := key.left(-1)
    if group=="percent":
        return 100.0
    if key=="size2" and item.kind==7:
        return row.size[0]-row.size[1]*2
    return row[group][Coords.COMPONENT[axis]]*(1 if group=="size" else Coords.SIGN[axis])

func sync():
    if motion_form:
        motion_form.sync()
        return
    if motion_button and item:
        motion_button.text = "运动设置  ·  "+Item.Motion.TYPES[int(item.motion.type)]+"   [5]"
    if not item or not is_instance_valid(item) or inputs.is_empty():
        return
    updating = true
    var row := item.record()
    for k in inputs:
        if editing!=k:
            var spec := "%.2f" if k.begins_with("angles") else "%.1f" if k.begins_with("percent") else "%.3f"
            var displayed := spec%value(k,row)
            inputs[k].text = displayed.trim_prefix("-") if displayed.to_float()==0 else displayed
            inputs[k].tooltip_text = inputs[k].text
    if form:
        form.sync(item.rules,editor.training)
    if item.role=="spawn":
        updating = false
        return
    lock.text = "比例锁定" if item.locked else "自由比例"
    lock.modulate = UI.ACCENT if item.locked else Color.WHITE
    if not color_open:
        picker.color = item.material_override.albedo_color if item.material_override is StandardMaterial3D else Color.WHITE
    updating = false

func modified(key: String,number: float,row: Dictionary) -> Dictionary:
    var axis := key.right(1).to_int()
    var i: int = Coords.COMPONENT[axis]
    var group := key.left(-1)
    if not is_finite(number) or absf(number)>1000000:
        return {}
    if group in ["pos","angles"]:
        row[group][i] = number*Coords.SIGN[axis]
    else:
        var old := Item.vec(row.size)
        var d := old
        if number<=0:
            return {}
        if group=="percent":
            d = old*(number/100.0)
        elif item.kind==7:
            var hole := old.x-2*old.y
            if item.locked:
                d = old*(number/(hole if i==1 else old.x))
            elif i==0:
                d = Vector3(number,(number-hole)/2,number)
            else:
                d.y = (old.x-number)/2
        else:
            d = item.resized(old,i,number)
            if not is_equal_approx(d[i],number):
                return {}
        if not Item.valid_size(item.kind,d):
            return {}
        row.size = Item.values(d)
    return row

func submit(key: String):
    if updating or key!=editing or not item:
        return
    editing = ""
    var text: String = inputs[key].text.strip_edges()
    var row := item.record()
    if text!=inputs[key].tooltip_text:
        var result := modified(key,text.to_float(),row) if text.is_valid_float() else {}
        if result:
            editor.transformer.edit(result)
        else:
            editor.flash("数值无效，请检查尺寸和输入范围")
    sync()

func start_scrub(event,key,axis):
    if event is InputEventMouseButton and event.pressed and event.button_index==1:
        get_window().gui_release_focus()
        editor.transformer.begin()
        scrub = key
        original = value(key,item.record())
        start_x = (axis.get_global_transform()*event.position).x
        editor.camera.set_process(false)

func handle_scrub(event):
    if event is InputEventMouseMotion:
        var factor := 0.5 if scrub.begins_with("angles") or scrub.begins_with("percent") else 0.01
        factor *= 0.1 if event.shift_pressed else (10.0 if event.ctrl_pressed else 1.0)
        var row := modified(scrub,original+(event.position.x-start_x)*factor,editor.transformer.before.duplicate(true))
        if row:
            editor.transformer.preview(row)
    if event is InputEventMouseButton and not event.pressed and event.button_index==1:
        end_scrub(false)

func end_scrub(cancel):
    scrub = ""
    editor.camera.set_process(true)
    editor.transformer.finish(cancel)

func cancel_input() -> bool:
    if scrub!="":
        end_scrub(true)
        return true
    if editing!="":
        editing = ""
        get_window().gui_release_focus()
        sync()
        return true
    return false

func toggle_lock():
    var row := item.record()
    row.locked = not row.locked
    editor.transformer.edit(row)

func reset_group(group):
    var row := item.record()
    row[group] = Item.values(item.original_size if group=="size" else Vector3.ZERO)
    editor.transformer.edit(row)

func reset_color():
    var row := item.record()
    row.paint = ""
    editor.transformer.edit(row)

func begin_color():
    if not color_open:
        color_open = true
        editor.camera.set_process(false)
        editor.transformer.begin()

func preview_color(c: Color):
    if updating:
        return
    begin_color()
    var row := item.record()
    row.paint = c.to_html(false)
    editor.transformer.preview(row)

func end_color():
    if color_open:
        color_open = false
        editor.camera.set_process(true)
        editor.transformer.finish()





func update_rules(values: Dictionary):
    var row := item.record()
    row.rules = values
    editor.transformer.edit(row)
