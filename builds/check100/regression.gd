extends SceneTree
const R = preload("res://scripts/records.gd")
const Lib = R.Lib
const Store = R.Store
var failures := 0
var m
func check(ok,msg):
    if not ok:
        print("FAIL ",msg)
        failures += 1

func _initialize():
    run.call_deferred()

func snap(label):
    for i in 18:
        await process_frame
    if DisplayServer.get_name()!="headless":
        await RenderingServer.frame_post_draw
        root.get_texture().get_image().save_png("res://builds/check100/reg_"+label+".png")
    if m.page=="results":
        print(label," ",m.results.get_child(0).size)
        check(m.results.get_child(0).size.y<=662,"height")

func run():
    if not OS.get_user_data_dir().replace("\\","/").contains("/check100/"):
        quit(2)
        return
    var old := ConfigFile.new()
    old.set_value("1","duration",30)
    old.set_value("2","duration",0)
    old.save(Lib.PATH)
    root.size = Vector2i(1280,720)
    var scene = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    m = scene.get_node("Menu")
    var p = m.projects
    var t = m.target
    check(p.library.profiles[1].duration==30 and p.library.profiles[2].duration==0,"legacy")
    var d := Lib.defaults(0)
    var before := R.list_runs(0).size()
    m.show_page("projects")
    await snap("projects")
    p.edit(0)
    p.fields.duration.item_selected.emit(2)
    check(p.draft.duration==0,"duration")
    m.show_page("settings")
    m.options.select_tab(3)
    m.options.controls.live_score.button_pressed = false
    m.options.save()
    check(not m.P.read().live_score,"settings")
    m.begin_builtin(0,d)
    m._process(0.1)
    check(not m.timer.visible,"hud off")
    m.show_page("pause")
    await process_frame
    check(t.elapsed==0,"paused")
    m.resume()
    m.saved.live_score = true
    m._process(.1)
    check(m.timer.visible,"hud on")
    await snap("live")
    m.restart_run()
    check(t.elapsed==0 and R.list_runs(0).size()==before,"restart")
    m.show_page("home")
    m.begin_builtin(2,p.library.profiles[2])
    t._process(65)
    check(t.score==null and not t.ended,"infinite")
    m.show_page("home")
    for id in [1,2,4]:
        m.begin_builtin(id,Lib.defaults(id))
        t._process(.01)
        check(t.score!=null,"tracking")
    d.speed = 0.0
    d.countdown = 1
    for fps in [30,60,144,240]:
        m.begin_builtin(0,d)
        m.camera.look_at(t.global_position)
        t._process(.5)
        check(t.elapsed==0,"countdown")
        for i in 61*fps:
            t._process(1.0/fps)
        check(t.score.value()==6000 and t.elapsed==60,"fps %s"%fps)
    d = Lib.defaults(0)
    var g := R.group(0,d)
    d.tint = Color.RED
    check(R.group(0,d)==g,"color")
    d.speed += 1
    check(R.group(0,d)!=g,"speed")
    d = Lib.defaults(0)
    for i in 12:
        m.begin_builtin(0,d)
        t.score.track(true,30+i+sin(i*2)*5)
        t.elapsed = 59.99
        t._process(.1)
    check(R.list_runs(0).size()==before+16,"saved")
    var ui = m.results
    await snap("done")
    ui.history()
    await snap("history")
    ui.period = 1
    ui.metric = 1
    ui.scope = 1
    ui.order = 2
    ui.history()
    var record = ui.rows[-2]
    ui.summary(record,true)
    await snap("detail")
    ui.params()
    ui.back()
    check(FileAccess.file_exists(R.export_csv(ui.rows)),"csv")
    ui.train()
    check(m.historical and t.mode==0 and m.page=="","replay")
    m.show_page("home")
    m.open_history(0,d)
    ui.summary(record,true)
    ui.confirm()
    ui.back()
    check(FileAccess.file_exists(record.file),"cancel")
    ui.confirm()
    ui.remove_record()
    check(not FileAccess.file_exists(record.file),"delete")
    m.show_page("home")
    m.begin_builtin(3,Lib.defaults(3))
    m.camera.look_at(t.balls[0].global_position)
    check(t.shoot(),"click")
    m.camera.look_at(Vector3(0,30,0))
    check(not t.shoot() and t.score.value()==75,"miss")
    t._process(60.01)
    check(ui.latest.score==75 and ui.latest.rate==50,"click result")
    await snap("click")
    var data := Store.read_file("res://builds/check08/legacy.json")
    check(data.training.duration==0 and data.training.miss_cost==25,"old map")
    data.training.duration = 60
    var spawn = data.objects[6]
    var obj = data.objects[-1]
    obj.erase("motion")
    obj.rules = Store.Rules.TARGET.duplicate()
    obj.rules.respawn = false
    obj.rules.bonus = 30
    data.objects = [spawn,obj]
    m.run_id = "example"
    m.start_custom(data)
    m.camera.look_at(m.session.states.values()[0].obj.global_position)
    check(m.session.shoot(),"custom shot")
    m.session.advance(.016,false)
    check(ui.latest.score==130 and ui.latest.time<1 and R.snapshot(ui.latest)!={},"early")
    obj.rules.mode = 2
    obj.rules.end = 0
    m.start_custom(data)
    m.camera.look_at(m.session.states.values()[0].obj.global_position)
    m.session.advance(60.2,false)
    check(ui.latest.score==6000,"custom tracking")
    var previous_group=ui.latest.group
    data.training.duration=30
    check(Store.write("thirty",data)=="","map write")
    var timed=Store.read("thirty")
    check(timed.training.duration==30,"map load")
    m.start_custom(timed)
    m.camera.look_at(m.session.states.values()[0].obj.global_position)
    m.session.advance(30.1,false)
    check(ui.latest.score==3000 and ui.latest.duration==30 and not ui.latest.movie and not ui.latest.has("slices"),"map result")
    check(ui.latest.group!=previous_group and R.snapshot(ui.latest).training.duration==30,"map group")
    data.training.duration=60
    m.show_page("home")
    data.training.mode = 1
    obj.rules.mode = -1
    m.run_id = "example"
    m.start_custom(data)
    m.camera.look_at(Vector3(0,30,0))
    m.session.shoot()
    for i in 45:
        m.session.advance(.01,true)
    check(m.session.score.shots==5,"automatic misses")
    m.show_page("home")
    var count := R.list_runs("example").size()
    m.show_page("workshop")
    m.workshop.open(1,"example",data)
    var editor = m.workshop.editor
    editor.training_settings()
    editor.settings_form.fields.duration.item_selected.emit(2)
    check(editor.settings_form.values.duration==0,"workshop duration")
    editor.settings_form.fields.duration.item_selected.emit(0)
    check(editor.settings_form.values.duration==30,"workshop 30s")
    editor.settings_form.fields.duration.item_selected.emit(1)
    editor.confirm()
    editor.test_map()
    check(m.trial,"F5")
    m.session.advance(60.1,false)
    check(not m.trial and m.page=="workshop" and R.list_runs("example").size()==count,"trial not saved")
    m.show_page("home")
    data.training.duration = 0
    obj.rules.end = 1
    m.run_id = "example"
    m.start_custom(data)
    m.camera.look_at(m.session.states.values()[0].obj.global_position)
    m.session.shoot()
    m.session.advance(.1,false)
    check(m.page=="home" and R.list_runs("example").size()==count,"unlimited map end")
    root.size = Vector2i(800,450)
    m.open_history(4,Lib.defaults(4))
    await snap("empty")
    m.results.back()
    check(m.page=="projects","history back")
    m.show_page("home")
    m.start_game()
    m.target._process(60.1)
    var key := InputEventKey.new()
    key.pressed = true
    key.keycode = KEY_R
    m._input(key)
    check(m.page=="" and not t.ended and t.elapsed==0,"R")
    m.show_page("home")
    await process_frame
    print("V08 FAILURES ",failures)
    quit(failures)

