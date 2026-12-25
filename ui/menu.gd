extends CanvasLayer

const Session = preload("res://workshop/training_session.gd")
const Store = preload("res://workshop/project_store.gd")
const UI = preload("res://workshop/widgets.gd")
var deletion: ColorRect
var session: Session
var trial := false
var trial_data := {}
const P = preload("res://ui/preferences.gd")
var saved := P.read()
var options := preload("res://ui/settings.gd").new()
var runtime := preload("res://ui/runtime.gd").new()
var hint: Label
var projects := preload("res://ui/projects.gd").new()
var workshop := preload("res://workshop/workshop.gd").new()
const Records = preload("res://scripts/records.gd")
var playback: Control
var results := preload("res://ui/results.gd").new()
var run_id
var run_config := {}
var run_aim := {}
var historical := false
var project_title: Label
var guide := Label.new()
var timer := Label.new()
var gear := Button.new()
var shade := ColorRect.new()
const Nav = preload("res://ui/nav.gd")
var backdrop := ColorRect.new()
var fx := ShaderMaterial.new()
var transition: Tween
var pages := {}
var home := preload("res://ui/home.gd").new()
var origin := "home"
var preview_time := 0.0
@onready var target = $"../Target"
var page := ""

@onready var camera = $"../Camera"
@onready var dot = $"../Crosshair/Dot"

func style(color: Color, radius := 10) -> StyleBoxFlat:
    var box := StyleBoxFlat.new()
    box.bg_color = color
    box.set_corner_radius_all(radius)
    return box

func button(parent: Control, title: String, action: Callable, primary := false) -> Button:
    var b := Button.new()
    parent.add_child(b)
    b.text = title
    b.custom_minimum_size.y = 44
    b.add_theme_stylebox_override("normal", style(Color("17689e" if primary else "293749")))
    b.add_theme_stylebox_override("hover", style(Color("2383c0" if primary else "3b5068")))
    b.add_theme_stylebox_override("pressed", style(Color("145883")))
    b.pressed.connect(action)
    return b

func panel(key: String, title: String, width: int) -> VBoxContainer:
    var center := CenterContainer.new()
    shade.add_child(center)
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    pages[key] = center
    center.hide()
    var card := PanelContainer.new()
    center.add_child(card)
    var bg := style(Color("142031"), 18)
    bg.set_content_margin_all(26)
    bg.set_border_width_all(1)
    bg.border_color = Color("a5dfff38")
    bg.shadow_size = 20
    bg.shadow_color = Color("00081750")
    card.add_theme_stylebox_override("panel", bg)
    var box := VBoxContainer.new()
    card.add_child(box)
    box.custom_minimum_size.x = width
    box.add_theme_constant_override("separation", 14)
    var header := Label.new()
    box.add_child(header)
    header.text = title
    header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    header.add_theme_font_size_override("font_size", 25)
    header.custom_minimum_size.y = 50
    return box

func _ready():
    get_window().focus_exited.connect(func(): Input.mouse_mode = Input.MOUSE_MODE_VISIBLE)
    var font := SystemFont.new()
    font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "SimHei"])
    shade.theme = Theme.new()
    shade.theme.default_font = font
    shade.theme.default_font_size = 18
    add_child(gear)
    gear.position = Vector2(24,24)
    gear.size = Vector2(48,48)
    gear.focus_mode = Control.FOCUS_NONE
    gear.add_theme_stylebox_override("normal", style(Color("111e32bb"),24))
    gear.add_theme_stylebox_override("hover", style(Color("197bb8"),24))
    gear.add_theme_stylebox_override("pressed", style(Color("155c88"),24))
    gear.draw.connect(draw_gear)
    gear.pressed.connect(show_page.bind("pause"))
    fx.shader = preload("res://ui/backdrop.gdshader")
    backdrop.material = fx
    backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(backdrop)
    backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    home.theme = shade.theme
    add_child(home)
    home.selected.connect(navigate)
    add_child(shade)
    shade.color = Color(0.02,0.05,0.1,0.42)
    shade.position = Vector2.ZERO
    shade.hide()
    var pause := panel("pause","游戏暂停",306)
    pause_label(pause,"水平跟枪",Color("79d5ff"))
    project_title = pause.get_child(-1)
    Nav.decorate(button(pause,"继续游戏",resume),"start")
    Nav.decorate(button(pause,"选择项目",show_page.bind("projects")),"projects")
    Nav.decorate(button(pause,"游戏设置",show_page.bind("settings")),"settings")
    Nav.decorate(button(pause,"返回主界面",show_page.bind("home")),"home")
    pause_label(pause,"Esc    继续游戏",Color("a6bdd5"))
    hint = pause.get_child(-1)
    shade.add_child(projects)
    projects.hide()
    pages["projects"] = projects
    projects.leave.connect(back)
    projects.launch.connect(start_game)
    shade.add_child(results)
    pages["results"] = results
    results.hide()
    projects.history.connect(open_history)
    results.leave.connect(show_page.bind("projects"))
    results.watch.connect(watch_record)
    results.home.connect(show_page.bind("home"))
    results.again.connect(restart_run)
    results.replay.connect(replay_record)
    shade.add_child(workshop)
    workshop.hide()
    workshop.leave.connect(back)
    workshop.test_requested.connect(start_trial)
    projects.edit_map.connect(edit_custom)
    projects.delete_requested.connect(ask_delete)
    workshop.delete_requested.connect(ask_delete)
    pages["workshop"] = workshop
    add_child(guide)
    guide.theme = shade.theme
    guide.mouse_filter = Control.MOUSE_FILTER_IGNORE
    guide.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
    guide.grow_horizontal = Control.GROW_DIRECTION_BOTH
    guide.offset_top = -85
    guide.add_theme_constant_override("outline_size",5)
    guide.add_theme_color_override("font_outline_color",Color("102033"))
    guide.hide()
    add_child(timer)
    timer.theme = shade.theme
    timer.mouse_filter = Control.MOUSE_FILTER_IGNORE
    timer.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
    timer.grow_horizontal = Control.GROW_DIRECTION_BOTH
    timer.offset_top = 25
    timer.add_theme_color_override("font_outline_color",Color("102033"))
    timer.add_theme_constant_override("outline_size",6)
    timer.add_theme_font_size_override("font_size",26)
    timer.hide()
    target.finished.connect(finish_run)
    timer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    target.hit.connect(runtime.play.bind("hit"))
    target.ready_to_play.connect(runtime.play.bind("cue"))
    add_child(runtime)
    shade.add_child(options)
    options.hide()
    pages["settings"] = options
    options.close_requested.connect(back)
    options.applied.connect(commit)
    options.audition.connect(runtime.play)
    var confirm := panel("exit","确定退出游戏？",280)
    button(confirm,"返回",back,true)
    button(confirm,"确认退出",get_tree().quit)
    get_viewport().size_changed.connect(layout)
    layout()
    apply_settings()
    runtime.apply(saved)
    show_page("home")
    options.updates.refreshed.connect(refresh_update_link)
    if saved.auto_update_check:
        options.updates.check_now.call_deferred()

func refresh_update_link():
    home.update_link.visible = options.updates.tag!=""
    home.update_link.text = "发现新版 "+options.updates.tag+"  ›"

func pause_label(parent: Control, title: String, tint: Color):
    var label := Label.new()
    parent.add_child(label)
    label.text = title
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    label.add_theme_font_size_override("font_size",15)
    label.modulate = tint

func layout():
    var viewport := get_viewport().get_visible_rect().size
    if viewport.x<=0 or viewport.y<=0:
        return
    var factor := minf(1.0,minf(viewport.x/500.0,viewport.y/540.0))
    if page in ["settings","projects","results"]:
        factor = minf(1.25,minf(viewport.x/1030.0,viewport.y/670.0))
    elif page=="workshop":
        factor = minf(1.5,minf(viewport.x/1000.0,viewport.y/600.0))
    if not saved.is_empty() and saved.preset==2 and page!="home" and not (historical and page==""):
        camera.fov = clampf(P.convert(90,0.75*viewport.x/viewport.y),P.FOV_MIN,P.FOV_MAX)
    shade.scale = Vector2.ONE * factor
    shade.size = viewport / factor
    var zoom := minf(1.35,minf(viewport.x/880.0,viewport.y/650.0))
    home.scale = Vector2.ONE * zoom
    home.size = viewport / zoom

func draw_gear():
    var c := gear.size / 2
    for i in 8:
        var d := Vector2.RIGHT.rotated(i * PI/4)
        gear.draw_line(c+d*9,c+d*14,Color.WHITE,5,true)
    gear.draw_arc(c,8,0,TAU,64,Color.WHITE,6,true)

func apply_settings():
    camera.degrees_per_pixel = P.sensitivity(saved)
    camera.axes = Vector2(saved.horizontal,saved.vertical*(-1 if saved.invert else 1))
    camera.release_key = saved.release
    camera.fov = saved.fov
    hint.text = P.key_name(saved.pause)+"    继续游戏"
    gear.tooltip_text = "暂停游戏 · 按住 "+P.key_name(saved.release)+" 释放鼠标"
    dot.configure(saved)
    fx.set_shader_parameter("blur",saved.blur)

func commit(data: Dictionary):
    saved = data
    if origin=="pause":
        historical = false
        run_aim = saved.duplicate()
    runtime.apply(saved)
    apply_settings()
    if origin=="pause" and target.recording:
        target.recording.style(target.elapsed,saved)
    back()

func navigate(key: String):
    if key == "updates":
        show_page("settings")
        options.select_tab(6)
    elif key == "start":
        start_game()
    else:
        show_page(key)

func back():
    show_page(origin)

func show_page(key: String):
    if key!="results":
        results.replay_stream = {}
    guide.hide()
    timer.hide()
    if (key=="results" and page=="") or (key=="home" and origin=="pause"):
        runtime.play("end")
    elif page!="":
        runtime.play("click")
    get_tree().paused = true
    runtime.limit()
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    gear.hide()
    dot.hide()
    if key in ["home","pause"]:
        origin = key
    backdrop.show()
    fx.set_shader_parameter("home",key=="home")
    page = key
    if key=="workshop" and not workshop.editor:
        workshop.browse()
    layout()
    home.visible = key == "home"
    shade.visible = not home.visible
    for k in pages:
        pages[k].visible = k == key
    var active: Control = home.stack if home.visible else pages[key].get_child(0)
    if transition:
        transition.kill()
    active.modulate.a = 0.0
    active.scale = Vector2.ONE * 0.98
    transition = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
    transition.tween_property(active,"modulate:a",1.0,0.18)
    transition.tween_property(active,"scale",Vector2.ONE,0.18)
    if key == "settings":
        options.open(saved)
    if key=="projects":
        projects.browse()
    if key == "home":
        historical = false
        run_config = {}
        clear_session()
        target.home()
        home.current.text = "      当前项目     /     "+projects.current_name().left(19)
        camera.position = Vector3(0,1.7,3)
        camera.rotation_degrees = Vector3(4,17,0)
        camera.fov = 76
        target.material.albedo_color = target.idle_color
        target.tracking = false

func _process(delta: float):
    if page=="":
        var active = session if session else target
        guide.text = "" if session else target.direction_hint()
        guide.visible = not guide.text.is_empty()
        timer.visible = active.delay>0 or (saved.live_score and active.score!=null)
        if active.delay>0:
            timer.text = str(ceili(active.delay))
        elif timer.visible:
            timer.text = "%.2f 秒    %d 分    %s %.2f%%"%[maxf(0,active.data.duration-active.elapsed),active.score.value(),"命中" if active.score.click_mode else "跟枪",active.score.percent(active.elapsed)]
    if origin == "home" and page not in ["","workshop","results","playback"]:
        preview_time += delta
        target.position.x = 1.15 * sin(preview_time * 0.78)
        camera.rotation_degrees = Vector3(4.0+0.6*sin(preview_time*0.32),17.0+1.4*sin(preview_time*0.4),0)
        if page == "home":
            var center: Vector2 = camera.unproject_position(target.global_position)
            var edge: Vector2 = camera.unproject_position(target.global_position + camera.global_basis.y * target.radius)
            fx.set_shader_parameter("center",center/get_viewport().get_visible_rect().size)
            fx.set_shader_parameter("radius",center.distance_to(edge))

func start_game():
    if trial:
        start_custom(trial_data)
        return
    historical = false
    if projects.library.custom!="":
        var data := Store.read(projects.library.custom)
        var issue := Store.Rules.issue(data)
        if issue:
            show_page("projects")
            projects.error(issue)
            return
        run_id = projects.library.custom
        start_custom(data)
        return
    var id: int = projects.library.current
    begin_builtin(id,projects.library.profiles[id])

func begin_builtin(id: int,profile: Dictionary):
    run_id = id
    run_config = profile.duplicate(true)
    clear_session()
    camera.rotation = Vector3.ZERO
    prepare_aim()
    project_title.text = projects.Library.TITLES[id]
    runtime.last_hit = false
    target.start(id,profile)
    if target.delay<=0:
        runtime.play("cue")
    resume()
    target.begin_capture(saved)

func resume():
    results.replay_stream = {}
    backdrop.hide()
    page = ""
    home.hide()
    shade.hide()
    gear.show()
    dot.show()
    get_tree().paused = false
    runtime.limit()
    if historical:
        prepare_aim()
    elif saved.preset==2:
        layout()
        run_aim.fov = camera.fov
    if not Input.is_key_pressed(saved.release):
        Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _input(event):
    if playback:
        if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
            get_viewport().set_input_as_handled()
            close_playback()
        return
    if deletion:
        if event is InputEventKey:
            get_viewport().set_input_as_handled()
            if event.pressed and event.keycode==KEY_ESCAPE:
                close_delete()
        return
    if page=="workshop":
        if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE:
            get_viewport().set_input_as_handled()
            workshop.back()
        return
    if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and page=="" and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
        if session:
            session.shoot()
        else:
            target.shoot()
        return
    if not event is InputEventKey or event.echo:
        return
    if page=="results":
        if event.pressed and event.keycode==KEY_ESCAPE:
            get_viewport().set_input_as_handled()
            results.back()
        elif event.pressed and event.keycode==saved.restart and results.view=="done":
            get_viewport().set_input_as_handled()
            restart_run()
        return
    if page=="settings":
        if options.capture!="":
            get_viewport().set_input_as_handled()
            options.bind_event(event)
        elif event.pressed and event.keycode==KEY_ESCAPE:
            get_viewport().set_input_as_handled()
            options.cancel()
        return
    if event.pressed and (event.keycode==KEY_ESCAPE or event.keycode==saved.pause):
        get_viewport().set_input_as_handled()
        match page:
            "pause": resume()
            "":
                if trial:
                    end_trial()
                else:
                    show_page("pause")
            "projects": projects.back()
            "home": pass
            _: back()
    elif event.keycode==saved.release and page=="":
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if event.pressed else Input.MOUSE_MODE_CAPTURED
    elif event.pressed and event.keycode==saved.restart and page=="":
        restart_run()
    elif event.pressed and event.keycode==saved.fullscreen:
        runtime.display(2 if get_window().mode==Window.MODE_WINDOWED else 0)
    elif event.pressed and event.keycode==saved.stats:
        runtime.settings.fps = not runtime.settings.fps




func clear_session():
    if session:
        session.get_parent().remove_child(session)
        session.queue_free()
        session = null
    camera.environment = null
    $"../Room".show()
    target.show()

func start_custom(data: Dictionary):
    clear_session()
    target.home()
    target.hide()
    $"../Room".hide()
    run_config = data.duplicate(true)
    prepare_aim()
    camera.environment = preload("res://workshop/templates.gd").sky_environment()
    project_title.text = data.title.left(16)
    session = Session.new()
    get_parent().add_child(session)
    session.cue.connect(runtime.play.bind("cue"))
    session.hit.connect(runtime.play.bind("hit"))
    session.finished.connect(custom_finished)
    session.build(data,camera,self)
    resume()
    if trial:
        gear.hide()

func custom_finished():
    if trial:
        end_trial()
    else:
        finish_run()

func prepare_aim():
    apply_settings()
    if not historical:
        run_aim = saved.duplicate()
    camera.degrees_per_pixel = P.sensitivity(run_aim)
    camera.axes = Vector2(run_aim.horizontal,run_aim.vertical*(-1 if run_aim.invert else 1))
    camera.fov = run_aim.fov

func open_history(id,config):
    if config:
        results.open(id,config)
        show_page("results")

func finish_run():
    var active_run = session if session else target
    if active_run.score==null:
        show_page("home")
        return
    var stats: Dictionary = active_run.score.result(active_run.elapsed)
    if run_id is int and run_id==7:
        stats.early = target.early
        stats.fastest = target.fastest*1000 if stats.hits else 0.0
        stats.slowest = target.slowest*1000
        stats.reaction = target.reaction_sum*1000/maxi(1,stats.hits)
    if run_id is int and run_id==9:
        stats.switches = target.switches
    var movie := {}
    if not session and target.recording:
        stats.slices = target.recording.breakdown(target.score.click_mode)
        movie = target.recording.pack()
        target.recording = null
    var result := Records.save(run_id,run_config,run_aim,stats)
    results.open(run_id,run_config,result,P.key_name(saved.restart),movie)
    show_page("results")

func watch_record():
    if page!="results" or results.view!="done" or not results.replay_stream:
        return
    page = "playback"
    shade.hide()
    backdrop.hide()
    target.hide()
    if session:
        session.hide()
        session.overlay.hide()
        $"../Room".show()
    playback = preload("res://ui/playback.gd").new()
    playback.theme = shade.theme
    add_child(playback)
    playback.closed.connect(close_playback)
    playback.setup(get_parent(),results.latest,run_config,results.replay_stream)

func close_playback():
    remove_child(playback)
    playback.queue_free()
    playback = null
    camera.make_current()
    if session:
        session.show()
        session.overlay.show()
        $"../Room".hide()
    else:
        target.show()
    show_page("results")

func restart_run():
    if trial:
        start_game()
    elif run_id is String:
        start_custom(run_config)
    else:
        begin_builtin(run_id,run_config)

func replay_record(r,config):
    historical = true
    run_id = r.id
    run_config = config
    run_aim = r.aim.duplicate()
    restart_run()

func start_trial(data: Dictionary):
    historical = false
    trial = true
    trial_data = data
    if not workshop.editor.close_trial.is_connected(end_trial):
        workshop.editor.close_trial.connect(end_trial)
    workshop.process_mode = Node.PROCESS_MODE_DISABLED
    start_custom(data)

func end_trial():
    trial = false
    trial_data = {}
    clear_session()
    workshop.process_mode = Node.PROCESS_MODE_INHERIT
    workshop.editor.previewing = false
    show_page("workshop")

func edit_custom(id: String):
    var data := Store.read(id)
    if not data:
        projects.error("项目文件无法读取")
        return
    origin = "home"
    clear_session()
    show_page("workshop")
    workshop.open(int(data.template),id,data)
    workshop.editor.leave.connect(show_page.bind("projects"),CONNECT_ONE_SHOT)



func ask_delete(entry: Dictionary):
    if deletion or page not in ["projects","workshop"]:
        return
    get_viewport().gui_release_focus()
    deletion = ColorRect.new()
    shade.add_child(deletion)
    deletion.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    deletion.color = Color("040b16c9")
    var center := CenterContainer.new()
    deletion.add_child(center)
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var box := UI.box(UI.panel(center,Color("15283f"),24,14),false,14)
    box.custom_minimum_size.x = 424
    UI.label(box,"永久删除此项目？",22)
    var title := UI.label(box,entry.title,19,UI.ACCENT)
    title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    UI.label(box,"项目 ID  "+entry.id,13,UI.MUTED).autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
    UI.label(box,"地图、备份和缩略图将永久删除，无法恢复。",16)
    if entry.id==projects.library.custom:
        UI.label(box,"当前项目将切换为「"+projects.Library.TITLES[projects.library.current]+"」。",15,UI.MUTED)
    var warning := UI.label(box,"",15,Color("ffbc7b"))
    warning.hide()
    var actions := UI.box(box,true,12)
    actions.alignment = BoxContainer.ALIGNMENT_END
    UI.button(actions,"取消",close_delete)
    UI.danger(UI.button(actions,"确认删除",confirm_delete.bind(entry.id,warning)))

func close_delete():
    shade.remove_child(deletion)
    deletion.queue_free()
    deletion = null

func confirm_delete(id: String,warning: Label):
    if not deletion:
        return
    var problem := Store.delete_project(id,projects.library)
    if problem:
        warning.text = problem
        warning.show()
        return
    close_delete()
    pages[page].browse()
