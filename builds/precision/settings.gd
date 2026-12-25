extends SceneTree
const P=preload("res://ui/preferences.gd")
const L=preload("res://scripts/presets.gd")
var failed=0
func _initialize():
    run.call_deferred()
func check(ok,label):
    if not ok:
        print("FAIL ",label)
        failed+=1
func snap(label):
    for i in 6:
        await process_frame
    if DisplayServer.get_name()!="headless":
        await RenderingServer.frame_post_draw
        root.get_texture().get_image().save_png("res://builds/precision/"+label+".png")
func run():
    if not OS.get_user_data_dir().replace("\\","/").contains("/precision/"):
        quit(2)
        return
    for pair in [[63.0,80.0],[90.0,90.0],[119.0,110.0]]:
        var old=ConfigFile.new()
        old.set_value("preferences","fov",pair[0])
        old.set_value("preferences","sens",0.35)
        old.save(P.PATH)
        check(P.read().fov==pair[1],"migration")
    P.write(P.DEFAULTS)
    var scene=load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    var m=scene.get_node("Menu")
    m.show_page("settings")
    var o=m.options
    check(not o.rows.mdc.visible,"hidden")
    o.controls.source.item_selected.emit(4)
    check(o.rows.mdc.visible and o.draft.sens==1.0 and o.draft.delta_fov==103.0,"delta defaults")
    print("default yaw ",P.sensitivity(o.draft)," cm ",914.4/800/P.sensitivity(o.draft))
    await snap("delta")
    o.controls.sens.value=3.0
    o.controls.delta_fov.value=90
    check(abs(P.sensitivity(o.draft)-0.03)<1e-8,"90")
    o.controls.delta_fov.value=120
    o.controls.mdc.value=0
    check(abs(P.sensitivity(o.draft)-0.03*sqrt(3.0))<1e-8,"mdc0")
    o.controls.mdc.value=1.33
    o.controls.delta_fov.value=110
    print("110 scale ",P.sensitivity(o.draft)/0.03)
    o.controls.source.item_selected.emit(0)
    check(o.draft.sens==0.1,"restore")
    o.controls.source.item_selected.emit(4)
    check(o.draft.sens==3.0,"remember")
    o.select_tab(1)
    var field=o.controls.fov
    check(field.min_value==80 and field.max_value==110,"bounds")
    o.change(10.0,"fov")
    check(o.draft.fov==80,"min")
    o.change(145.0,"fov")
    check(o.draft.fov==110,"max")
    o.reset("fov")
    check(o.draft.fov==103,"reset")
    await snap("fov")
    o.change(1,"axis")
    o.change(170.0,"fov")
    check(o.draft.fov==110,"vertical")
    o.reset("preset")
    o.save()
    var saved=P.read()
    check(saved.fov==103 and saved.source==4 and saved.delta_fov==110 and saved.mdc==1.33 and saved.sens==3,"save")
    var d=L.defaults(0)
    d.countdown=0
    d.duration=30
    m.begin_builtin(0,d)
    check(m.camera.fov==103 and abs(m.camera.degrees_per_pixel-P.sensitivity(saved))<1e-7,"live")
    for i in 1802:
        if not m.target.ended:
            m.target._process(1.0/60)
    var rec=m.results.latest
    check(rec.aim.delta_fov==110 and rec.aim.mdc==1.33 and rec.aim.source==4,"history")
    m.saved=P.DEFAULTS.duplicate()
    m.replay_record(rec,d)
    check(abs(m.camera.degrees_per_pixel-P.sensitivity(saved))<1e-7,"replay settings")
    m.show_page("home")
    for i in 25:
        await process_frame
    P.write(P.DEFAULTS)
    print("Settings failures ",failed)
    quit(failed)
