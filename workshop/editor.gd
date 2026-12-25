extends Control

signal leave
signal test_requested(data: Dictionary)
signal close_trial
const Rules = preload("res://workshop/training_rules.gd")
var training := Rules.MAP.duplicate()
var settings_form
var previewing := false
const UI = preload("res://workshop/widgets.gd")
const Templates = preload("res://workshop/templates.gd")
const Factory = preload("res://workshop/geometry_factory.gd")
const Store = preload("res://workshop/project_store.gd")
const PANEL = Color("142336")
const Snap = preload("res://workshop/snap_settings.gd")
var transformer := preload("res://workshop/transform_controller.gd").new()
var handles := preload("res://workshop/transform_gizmo.gd").new()
var motion_view := preload("res://workshop/motion_overlay.gd").new()
var tools := []
var space_button: Button
var stretch_button: Button
var labels_button: Button
var rotate_snap: OptionButton
var size_snap: OptionButton
var template := 1
var cube_room := false
var large_room := false
var project_id := ""
var project_name := ""
var loaded := {}
var camera := preload("res://workshop/editor_camera.gd").new()
var gizmo := preload("res://workshop/axis_gizmo.gd").new()
var grid := MeshInstance3D.new()
var objects: Node3D
var status: Label
var area := Control.new()
var view := SubViewport.new()
var library := preload("res://workshop/asset_library.gd").new()
var hierarchy := preload("res://workshop/hierarchy.gd").new()
var inspector := preload("res://workshop/inspector.gd").new()
var factory := Factory.new()
var selection := preload("res://workshop/selection.gd").new()
var ghost := preload("res://workshop/placement.gd").new()
var snap := OptionButton.new()
var toggle := CheckButton.new()
var heading: Label
var undo_button: Button
var redo_button: Button
var history := UndoRedo.new()
var revision := 0
var saved_revision := 0
var serial := 0
var next_id := 1
var by_id := {}
var names := {}
var counters := {}
var modal: ColorRect
var field: LineEdit
var notice: Label
var dialog_mode := ""
var pending := ""
var pressed_tile := -1
var press_at := Vector2.ZERO
var dragging_tile := false
var right_travel := 0.0
var message := ""
var message_until := 0
var last_pointer := Vector2.INF
var last_transform := Transform3D.IDENTITY
var last_hit := {}
var previous_quit := true

func _ready():
    previous_quit = get_tree().auto_accept_quit
    get_tree().auto_accept_quit = false
    var root := UI.panel(self,Color("081522"),0)
    root.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    var stack := UI.box(root,false,2)
    var bar := UI.box(UI.panel(stack,PANEL,9),true,6)
    UI.button(bar,"‹  工坊",request_exit)
    heading = UI.label(bar,"",16,UI.ACCENT)
    UI.grow(heading)
    heading.clip_text = true
    undo_button = tool_button(bar,"撤销",undo)
    redo_button = tool_button(bar,"重做",redo)
    undo_button.tooltip_text = "Ctrl + Z"
    redo_button.tooltip_text = "Ctrl + Y"
    transformer.editor = self
    handles.editor = self
    for i in 5:
        tools.append(tool_button(bar,["选择","移动","旋转","缩放","运动"][i],set_tool.bind(i)))
        tools[i].tooltip_text = "快捷键  "+str(i+1)
    space_button = tool_button(bar,"世界",switch_space)
    stretch_button = tool_button(bar,"单侧",switch_stretch)
    labels_button = tool_button(bar,"标注",switch_labels)
    tool_button(bar,"重置视角",camera.reset)
    tool_button(bar,"训练设置",training_settings)
    tool_button(bar,"▶ 测试",test_map).tooltip_text = "F5   测试未保存的场景，Esc 返回编辑"

    UI.button(bar,"保存",save,true).tooltip_text = "Ctrl + S"
    var body := UI.box(stack,true,2)
    UI.grow(body)
    var left := VSplitContainer.new()
    body.add_child(left)
    left.custom_minimum_size.x = 228
    var assets := UI.box(UI.panel(left,PANEL,10))
    UI.label(assets,"素材库",17)
    var scroll := ScrollContainer.new()
    assets.add_child(scroll)
    UI.grow(scroll)
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    scroll.custom_minimum_size.y = 100
    scroll.add_child(library)
    library.size_flags_horizontal = SIZE_EXPAND_FILL
    library.build(factory)
    library.chosen.connect(tile_down)
    var list := UI.panel(left,PANEL,10)
    list.add_child(hierarchy)
    list.custom_minimum_size.y = 148
    list.size_flags_vertical = SIZE_EXPAND_FILL
    left.get_child(0).size_flags_vertical = SIZE_EXPAND_FILL
    left.split_offset = 45
    var center := Control.new()
    body.add_child(center)
    UI.grow(center)
    build_view(center)
    objects.get_parent().add_child(ghost)
    hierarchy.build(objects,library.icons)
    hierarchy.picked.connect(select)
    hierarchy.focus_requested.connect(focus_selected)
    hierarchy.rename_requested.connect(rename_selected)
    var right := UI.panel(body,PANEL,12)
    right.custom_minimum_size.x = 282
    var details := ScrollContainer.new()
    details.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    right.add_child(details)
    details.add_child(inspector)
    UI.grow(inspector)
    inspector.add_theme_constant_override("separation",6)
    var footer := UI.box(UI.panel(stack,PANEL,5),true,10)
    footer.add_child(toggle)
    toggle.text = "参考网格  1 m"
    toggle.button_pressed = true
    toggle.toggled.connect(grid.set_visible)
    UI.label(footer,"移动",15,UI.MUTED)
    footer.add_child(snap)
    snap.focus_mode = FOCUS_NONE
    snap.add_theme_font_size_override("font_size",14)
    rotate_snap = Snap.option(footer,"旋转",Snap.ANGLE,4,"°")
    size_snap = Snap.option(footer,"缩放",Snap.LENGTH,3," m")
    for step in ghost.STEPS:
        snap.add_item("关闭" if step==0 else str(step)+" m")
    snap.select(ghost.step_index)
    snap.item_selected.connect(func(index): ghost.step_index = index)
    status = UI.label(footer,"",14,UI.ACCENT)
    UI.grow(status)
    status.clip_text = true
    status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    if loaded:
        training = loaded.get("training",Rules.MAP).duplicate()
        project_name = loaded.title
        rotate_snap.select(int(loaded.get("rotate_snap",4)))
        size_snap.select(int(loaded.get("size_snap",3)))
        handles.local_axes = loaded.get("local_axes",false)
        handles.stretch = loaded.get("stretch",true)
        handles.labels = loaded.get("labels",true)
        camera.position = vector(loaded.camera)
        camera.rotation = vector(loaded.rotation)
        camera.pivot = vector(loaded.pivot)
        camera.speed = loaded.speed
        ghost.step_index = int(loaded.snap)
        snap.select(ghost.step_index)
        toggle.button_pressed = loaded.grid
        if loaded.get("recovered",false):
            saved_revision = -1
            flash("已从备份恢复，请重新保存")
    large_room = template==1 and (loaded.is_empty() or loaded.get("large_room",false)==true)
    cube_room = large_room and (loaded.is_empty() or loaded.get("cube_room",false)==true)
    factory.configure_room(large_room,cube_room)
    for row in (loaded.objects if loaded else Templates.initial(template)):
        insert(row,-1)
    loaded = {}
    set_tool(0)
    select(null)
    refresh()
    get_window().focus_exited.connect(cancel_placement)
    get_window().focus_exited.connect(cancel_drag)

func tool_button(parent,text,action) -> Button:
    var b := UI.button(parent,text,action)
    for state in ["normal","hover","pressed","disabled"]:
        b.get_theme_stylebox(state).set_content_margin_all(7)
    b.add_theme_font_size_override("font_size",15)
    return b

func set_tool(index: int):
    cancel_placement()
    if index==4 and tools[4].disabled:
        flash("请先选择一个训练目标")
        return
    if motion_view.visible!=(index==4):
        motion_view.stop()
        motion_view.visible = index==4
        inspector.show_object(selection.selected,self)
    handles.mode = 0 if index==4 else index
    space_button.visible = index!=4
    for i in tools.size():
        tools[i].get_theme_stylebox("normal").bg_color = Color("147aad" if index==i else "233b53")
    space_button.text = "局部" if handles.local_axes or index==3 else "世界"
    space_button.disabled = index==3
    space_button.tooltip_text = "缩放使用局部轴" if index==3 else "X 切换世界 / 局部坐标"
    stretch_button.visible = index==3
    stretch_button.text = "单侧拉伸" if handles.stretch else "中心缩放"
    labels_button.visible = index==3
    labels_button.text = "标注开" if handles.labels else "标注关"
    handles.hot = -1

func switch_space():
    if handles.mode!=3 and not motion_view.visible:
        handles.local_axes = not handles.local_axes
        set_tool(handles.mode)

func switch_stretch():
    handles.stretch = not handles.stretch
    set_tool(handles.mode)

func switch_labels():
    handles.labels = not handles.labels
    set_tool(handles.mode)

func cancel_drag():
    motion_view.finish(true)
    handles.finish(true)
    if inspector.scrub!="":
        inspector.end_scrub(true)

func _exit_tree():
    get_tree().auto_accept_quit = previous_quit
    history.free()

func _notification(what):
    if what==NOTIFICATION_WM_CLOSE_REQUEST and is_inside_tree():
        if previewing:
            close_trial.emit()
            request_exit("quit")
            return
        if not modal:
            request_exit("quit")

func vector(a: Array) -> Vector3:
    return Vector3(a[0],a[1],a[2])

func flash(text: String):
    message = text
    message_until = Time.get_ticks_msec()+2700

func refresh():
    undo_button.disabled = not history.has_undo()
    redo_button.disabled = not history.has_redo()
    heading.text = "  "+(project_name if project_name else Templates.TITLES[template])+"  /  "+("未保存" if not project_id or dirty() else "已保存")
    heading.tooltip_text = heading.text

func dirty() -> bool:
    return revision!=saved_revision

func insert(row: Dictionary,index: int):
    var obj := factory.create(row)
    if obj.kind==8 and template==2:
        var mat := StandardMaterial3D.new()
        mat.albedo_color = Color("4c6176")
        obj.material_override = mat
    obj.initialize(row)
    objects.add_child(obj)
    if index>=0:
        objects.move_child(obj,index)
    names[obj.title] = true
    by_id[obj.uid] = obj
    next_id = maxi(next_id,obj.uid+1)
    hierarchy.add_entry(obj,index)
    last_pointer = Vector2.INF
    return obj

func select(obj):
    motion_view.stop()
    tools[4].disabled = not obj or obj.role!="target"
    if tools[4].disabled and motion_view.visible:
        set_tool(0)
    selection.choose(obj)
    hierarchy.select(obj)
    inspector.show_object(obj,self)

func change(row: Dictionary, index: int, action: String, version: int):
    var id := int(row.get("id",0))
    revision = version
    last_pointer = Vector2.INF
    match action:
        "map":
            training = row.duplicate()
            inspector.sync()
        "insert": select(insert(row,index))
        "remove":
            var obj = by_id[id]
            select(null)
            hierarchy.remove_entry(obj)
            names.erase(obj.title)
            by_id.erase(id)
            objects.remove_child(obj)
            obj.queue_free()
        "edit":
            var obj = by_id[id]
            obj.apply_record(row)
            if selection.selected!=obj:
                select(obj)
            else:
                inspector.sync()
                motion_view.restart()
        "rename":
            var obj = by_id[id]
            names.erase(obj.title)
            obj.title = row.title
            names[obj.title] = true
            hierarchy.update_entry(obj)
            select(obj)

func commit(action: String, row: Dictionary, index: int, previous: Dictionary={}):
    serial += 1
    history.create_action(action)
    history.add_do_method(change.bind(row,index,action,serial))
    var inverse = {"map":"map","insert":"remove","remove":"insert","rename":"rename","edit":"edit"}[action]
    history.add_undo_method(change.bind(previous if previous else row,index,inverse,revision))
    history.commit_action()
    refresh()

func undo():
    cancel_placement()
    if history.has_undo():
        history.undo()
        refresh()

func redo():
    cancel_placement()
    if history.has_redo():
        history.redo()
        refresh()

func delete_selected():
    var obj = selection.selected
    if obj:
        commit("remove",obj.record(),obj.get_index())

func rename_selected():
    if selection.selected:
        prompt("rename","重命名物体",selection.selected.title)

func focus_selected():
    var obj = selection.selected
    if obj:
        var radius: float = obj.dimensions.length()*0.5
        var aspect := minf(1,float(view.size.x)/maxf(1,view.size.y))
        camera.pivot = obj.position
        camera.position = obj.position+camera.basis.z*radius*1.15/sin(atan(tan(deg_to_rad(camera.fov/2))*aspect))

func tile_down(kind: int, pointer: Vector2):
    cancel_placement()
    pressed_tile = kind
    press_at = pointer
    dragging_tile = false

func begin_placement(kind: int):
    message_until = 0
    select(null)
    if kind==10:
        for obj in objects.get_children():
            if obj.role=="spawn":
                select(obj)
                flash("已有出生点，已选中，可直接移动")
                cancel_placement()
                return
    if kind>=8:
        var shape: Mesh
        if kind==8:
            shape = SphereMesh.new()
            shape.radius = 0.25
            shape.height = 0.5
        else:
            shape = CapsuleMesh.new()
            shape.radius = 0.25
            shape.height = 1.7
        ghost.start(kind,shape)
    else:
        ghost.start(kind,factory.geometry(kind))

func cancel_placement():
    pressed_tile = -1
    dragging_tile = false
    ghost.cancel()

func place(again: bool):
    if not ghost.valid:
        return
    var kind := ghost.kind
    var title := next_title(kind)
    var p := ghost.position
    var row := {"id":next_id,"kind":kind,"title":title,"pos":[p.x,p.y,p.z]}
    if kind>=8:
        row.role = "spawn" if kind==10 else "target"
        row.rules = (Rules.SPAWN if kind==10 else Rules.TARGET).duplicate()
        row.kind = 1 if kind==8 else 4
        row.size = [0.5,0.5 if kind==8 else 1.7,0.5]
    commit("insert",row,-1)
    if not again or kind==10:
        cancel_placement()

func next_title(kind: int) -> String:
    var title := ""
    while title=="" or names.has(title):
        counters[kind] = counters.get(kind,0)+1
        title = "%s_%03d"%[library.NAMES[kind-8] if kind>=8 else Factory.NAMES[kind],counters[kind]]
    return title

func point_at(pointer: Vector2) -> Dictionary:
    var rect := area.get_global_rect()
    if not rect.has_point(pointer) or modal or camera.drag:
        ghost.hide()
        selection.hover(null)
        return {}
    var pixel := (pointer-rect.position)/rect.size*Vector2(view.size)
    var ray := camera.project_ray_normal(pixel)
    if last_pointer!=pixel or last_transform!=camera.transform:
        last_hit = selection.pick(objects,camera.position,ray)
        last_transform = camera.transform
        last_pointer = pixel
    if ghost.kind>=0:
        ghost.update_at(camera.position,ray,last_hit)
        selection.hover(null)
    else:
        selection.hover(last_hit.get("object"))
    return last_hit

func project_data(title: String) -> Dictionary:
    var rows := []
    for obj in objects.get_children():
        rows.append(obj.record())
    var result := {"format":3,"room_height":40 if cube_room else 0,"cube_room":cube_room,"large_room":large_room,"training":training.duplicate(),"rotate_snap":rotate_snap.selected,"size_snap":size_snap.selected,
        "local_axes":handles.local_axes,"stretch":handles.stretch,"labels":handles.labels,"title":title,"objects":rows,"template":template,
        "snap":ghost.step_index,"grid":grid.visible,"speed":camera.speed}
    for pair in [["camera",camera.position],["rotation",camera.rotation],["pivot",camera.pivot]]:
        result[pair[0]] = [pair[1].x,pair[1].y,pair[1].z]
    return result

func save():
    cancel_placement()
    if project_id=="":
        prompt("save","保存项目",Templates.TITLES[template])
    else:
        write_project(project_name)

func write_project(title: String):
    var id := project_id
    if id=="":
        for info in Store.projects():
            if info.title==title:
                notice.text = "已有同名项目，请换个名称"
                return
        id = str(Time.get_ticks_usec())+"_"+str(randi())
    var error := Store.write(id,project_data(title))
    if error:
        if modal:
            notice.text = error
        else:
            pending = ""
            flash(error)
        return
    project_id = id
    save_thumbnail(id)
    project_name = title
    saved_revision = revision
    refresh()
    flash("已保存  ·  "+title)
    close_prompt()
    if pending:
        finish_exit()

func request_exit(action:="back"):
    camera.release()
    cancel_placement()
    cancel_drag()
    get_window().gui_release_focus()
    pending = action
    if dirty():
        prompt("exit","场景有未保存的修改","")
    else:
        finish_exit()

func finish_exit():
    if pending=="quit":
        get_tree().quit()
    else:
        leave.emit()

func close_prompt():
    if modal:
        remove_child(modal)
        modal.queue_free()
        modal = null
    camera.set_process(true)
    dialog_mode = ""

func dismiss():
    pending = ""
    close_prompt()

func prompt(mode: String, title: String, initial: String):
    close_prompt()
    camera.release()
    camera.set_process(false)
    dialog_mode = mode
    modal = ColorRect.new()
    add_child(modal)
    modal.color = Color("050b16b0")
    modal.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    var center := CenterContainer.new()
    modal.add_child(center)
    center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    var box := UI.box(UI.panel(center,PANEL,24,12),false,14)
    box.custom_minimum_size.x = 380
    UI.label(box,title,21)
    if mode=="training":
        settings_form = preload("res://workshop/rules_form.gd").new()
        box.add_child(settings_form)
        settings_form.setup(training,training)
    elif mode!="exit":
        field = LineEdit.new()
        box.add_child(field)
        field.max_length = 48
        field.text = initial
        field.select_all()
        field.grab_focus()
        field.text_submitted.connect(func(_value): confirm())
    notice = UI.label(box,"放弃后将丢失本次未保存的修改。" if mode=="exit" else "",15,UI.MUTED)
    var actions := UI.box(box,true)
    UI.button(actions,"取消",dismiss)
    if mode=="exit":
        UI.button(actions,"放弃修改",finish_exit)
    var gap := Control.new()
    actions.add_child(gap)
    UI.grow(gap)
    UI.button(actions,"确定" if mode.begins_with("preset_") else "应用" if mode=="training" else "确定" if mode=="rename" else "保存并退出" if mode=="exit" else "保存项目",confirm,true)

func confirm():
    if dialog_mode=="training":
        settings_form.flush()
        if settings_form.values!=training:
            commit("map",settings_form.values.duplicate(),-1,training.duplicate())
        close_prompt()
        return
    if dialog_mode=="exit":
        close_prompt()
        save()
        return
    var title := field.text.strip_edges()
    if title=="":
        notice.text = "名称不能为空"
        return
    if dialog_mode.begins_with("preset_"):
        inspector.motion_form.confirm(dialog_mode,title)
    elif dialog_mode=="save":
        write_project(title)
    elif dialog_mode=="rename":
        var obj = selection.selected
        if title!=obj.title:
            if names.has(title):
                notice.text = "场景中已有同名物体"
                return
            var row = obj.record()
            row.title = title
            commit("rename",row,obj.get_index(),obj.record())
        close_prompt()

func escape():
    if modal:
        dismiss()
    elif motion_view.active!="":
        motion_view.finish(true)
    elif motion_view.actors:
        motion_view.stop()
    elif handles.active>=0:
        handles.finish(true)
    elif inspector.cancel_input():
        return
    elif camera.drag:
        camera.release()
    elif ghost.kind>=0 or pressed_tile>=0:
        cancel_placement()
    elif hierarchy.search.has_focus():
        hierarchy.search.release_focus()
    elif selection.selected:
        select(null)
    else:
        request_exit()

func _input(event: InputEvent):
    if modal:
        return
    if event is InputEventKey and event.pressed and event.keycode==KEY_F5 and not event.echo:
        test_map()
        get_viewport().set_input_as_handled()
        return
    if motion_view.active!="":
        if event is InputEventMouseMotion:
            motion_view.drag(motion_view.get_global_transform().affine_inverse()*event.position)
        elif event is InputEventMouseButton and event.button_index==1 and not event.pressed:
            motion_view.finish()
        if event is InputEventMouse:
            get_viewport().set_input_as_handled()
        return
    if inspector.color_open:
        return
    if inspector.scrub!="":
        inspector.handle_scrub(event)
        return
    if handles.active>=0:
        if event is InputEventMouseMotion:
            handles.drag(handles.get_global_transform().affine_inverse()*event.position,event.ctrl_pressed)
        elif event is InputEventMouseButton and event.button_index==1 and not event.pressed:
            handles.finish()
        if event is InputEventMouse:
            get_viewport().set_input_as_handled()
        return
    if event is InputEventMouseButton and event.pressed and event.button_index==1:
        var focus := get_window().gui_get_focus_owner()
        if focus is LineEdit and not focus.get_global_rect().has_point(event.position):
            focus.release_focus()
    if event is InputEventKey and event.pressed and not event.echo and camera.keyboard_available():
        if event.ctrl_pressed:
            match event.keycode:
                KEY_Z: undo()
                KEY_Y: redo()
                KEY_S:
                    camera.saving = true
                    save()
                _: return
            get_viewport().set_input_as_handled()
            return
        if ghost.kind<0:
            match event.keycode:
                KEY_1,KEY_2,KEY_3,KEY_4,KEY_5: set_tool(event.keycode-KEY_1)
                KEY_X: switch_space()
                KEY_END: transformer.drop()
                KEY_DELETE: delete_selected()
                KEY_F: focus_selected()
                KEY_F2: rename_selected()
                _: camera.handle_input(event); return
            get_viewport().set_input_as_handled()
            return
    if event is InputEventMouseMotion:
        if camera.drag==MOUSE_BUTTON_RIGHT:
            right_travel += event.screen_relative.length()
        if pressed_tile>=0 and not dragging_tile and event.position.distance_to(press_at)>6:
            dragging_tile = true
            begin_placement(pressed_tile)
    if event is InputEventMouseButton:
        var inside := area.get_global_rect().has_point(event.position)
        if event.button_index==MOUSE_BUTTON_RIGHT:
            if event.pressed:
                right_travel = 0
            elif camera.drag==MOUSE_BUTTON_RIGHT and right_travel<5:
                cancel_placement()
        if event.button_index==MOUSE_BUTTON_LEFT:
            if not event.pressed and pressed_tile>=0:
                if dragging_tile or inside:
                    if inside:
                        if not dragging_tile:
                            begin_placement(pressed_tile)
                        point_at(event.position)
                        place(event.shift_pressed)
                    else:
                        cancel_placement()
                else:
                    begin_placement(pressed_tile)
                pressed_tile = -1
                dragging_tile = false
            elif event.pressed and inside and not event.alt_pressed and not camera.drag:
                get_window().gui_release_focus()
                if motion_view.visible:
                    if motion_view.bar.get_global_rect().has_point(event.position):
                        return
                    if motion_view.begin(motion_view.get_global_transform().affine_inverse()*event.position):
                        get_viewport().set_input_as_handled()
                        return
                if ghost.kind<0 and handles.begin(handles.get_global_transform().affine_inverse()*event.position,event.shift_pressed):
                    get_viewport().set_input_as_handled()
                    return
                var hit := point_at(event.position)
                if ghost.kind>=0:
                    place(event.shift_pressed)
                else:
                    select(hit.get("object"))
    camera.handle_input(event)

func build_view(center: Control):
    var host := TextureRect.new()
    center.add_child(host)
    host.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    host.mouse_filter = MOUSE_FILTER_IGNORE
    host.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    view.own_world_3d = true
    host.add_child(view)
    host.texture = view.get_texture()
    view.msaa_3d = Viewport.MSAA_2X
    var world := Node3D.new()
    view.add_child(world)
    objects = Templates.build(world,template)
    var plane := PlaneMesh.new()
    plane.size = Vector2(360,360)
    grid.mesh = plane
    var mat := ShaderMaterial.new()
    mat.shader = preload("res://workshop/grid.gdshader")
    mat.set_shader_parameter("dark_surface",template!=0)
    grid.material_override = mat
    world.add_child(grid)
    grid.position.y = 0.005
    center.add_child(area)
    area.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    world.add_child(camera)
    camera.setup(area,template)
    area.clip_contents = true
    area.add_child(handles)
    handles.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    handles.mouse_filter = MOUSE_FILTER_IGNORE
    area.add_child(motion_view)
    motion_view.setup(self)
    center.add_child(gizmo)
    gizmo.camera = camera
    gizmo.mouse_filter = MOUSE_FILTER_IGNORE
    gizmo.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
    gizmo.offset_left = -118
    gizmo.offset_top = 10
    gizmo.offset_right = -10
    gizmo.offset_bottom = 118

func _process(_dt: float):
    var pixels := Vector2i(area.get_global_rect().size.round())
    if pixels.x > 0 and pixels.y > 0 and view.size != pixels:
        view.size = pixels
    grid.position.x = camera.position.x
    grid.position.z = camera.position.z
    gizmo.queue_redraw()
    handles.queue_redraw()
    if handles.active<0 and not modal and not motion_view.visible:
        var pos := handles.get_local_mouse_position()
        handles.hot = handles.pick(pos) if Rect2(Vector2.ZERO,handles.size).has_point(pos) and not camera.drag else -1
        if handles.hot<0:
            point_at(get_window().get_mouse_position())
        else:
            selection.hover(null)
    var hint := ""
    if ghost.kind>=0:
        hint = (library.NAMES[ghost.kind-8] if ghost.kind>=8 else Factory.NAMES[ghost.kind])+"   ·   左键放置   Shift 连放   右键取消"
    elif Time.get_ticks_msec()<message_until:
        hint = message
    elif selection.selected:
        hint = "已选择   "+selection.selected.title.left(16)
    status.text = hint if hint.length()>14 else "%s       移动速度  %.2f m/s       %d FPS    "%[hint,camera.speed,Engine.get_frames_per_second()]






func save_thumbnail(id: String):
    if DisplayServer.get_name()=="headless":
        return
    var image := view.get_texture().get_image()
    if image and not image.is_empty():
        image.resize(480,maxi(1,roundi(480.0*image.get_height()/image.get_width())),Image.INTERPOLATE_BILINEAR)
        if image.save_png(Store.DIR+id+".png")!=OK:
            flash("已保存地图，缩略图写入失败")

func training_settings():
    message_until = 0
    cancel_drag()
    cancel_placement()
    prompt("training","训练设置","")
    notice.text = "目标默认继承此设置，可在属性检查器中覆盖。"

func test_map():
    if motion_view.active!="" or modal or inspector.color_open or handles.active>=0 or inspector.scrub!="":
        return
    camera.release()
    cancel_placement()
    motion_view.stop()
    if inspector.form:
        inspector.form.flush()
    get_window().gui_release_focus()
    var data := project_data("试练")
    var issue := Rules.issue(data)
    if issue:
        flash(issue)
        return
    previewing = true
    test_requested.emit(data)
