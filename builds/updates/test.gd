extends SceneTree
const P=preload("res://ui/preferences.gd")
var errors=0
func _initialize():
    run.call_deferred()
func expect(ok,key):
    if not ok:
        print("FAIL ",key)
        errors+=1
func snap(key):
    for i in 18:
        await process_frame
    if DisplayServer.get_name()!="headless":
        await RenderingServer.frame_post_draw
        root.get_texture().get_image().save_png("res://builds/updates/"+key+".png")
func run():
    if not OS.get_user_data_dir().replace("\\","/").contains("/updates/"):
        quit(2)
        return
    var prefs=P.DEFAULTS.duplicate()
    prefs.menu_cap=2
    prefs.auto_update_check=false
    P.write(prefs)
    var scene=load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    await process_frame
    var m=scene.get_node("Menu")
    var o=m.options
    var u=o.updates
    expect(not u.busy and u.status=="尚未检查更新","disabled")
    expect(u.configured() and u.repo=="arthybilly/MyLab","repo")
    for tag in ["v0.10","1.0","V1.0.0","1.0.0-beta","../wrong"]:
        u.receive(0,200,[],JSON.stringify({"tag_name":tag}).to_utf8_buffer())
        expect(u.tag=="" and not m.home.update_link.visible,tag)
    u.receive(0,200,[],JSON.stringify({"tag_name":"v1.1","prerelease":true}).to_utf8_buffer())
    expect(u.tag=="","prerelease")
    u.receive(0,200,[],JSON.stringify({"tag_name":"v1.0.1","body":"模拟发布说明，仅用于测试。\n\n• 训练记录兼容性测试\n• 视野设置测试","html_url":"https://example.org"}).to_utf8_buffer())
    expect(m.home.update_link.visible and u.release_url()=="https://github.com/arthybilly/MyLab/releases/tag/v1.0.1","url")
    m.home.update_link.pressed.emit()
    await snap("mock")
    expect(o.tab==6 and o.visit_button.visible and o.release_notes.text.contains("模拟"),"notes")
    u.receive(0,200,[],JSON.stringify({"tag_name":"v1.0"}).to_utf8_buffer())
    expect(not o.visit_button.visible and not m.home.update_link.visible,"latest")
    for code in [404,403,429,500]:
        u.receive(0,code,[],PackedByteArray())
        print(code," ",u.status)
    u.receive(HTTPRequest.RESULT_TIMEOUT,0,[],PackedByteArray())
    expect(not o.check_button.disabled and u.status.contains("超时"),"timeout")
    o.controls.auto_update_check.button_pressed=true
    o.save()
    expect(P.read().auto_update_check,"saved")
    m.show_page("settings")
    o.select_tab(6)
    if DisplayServer.get_name()!="headless":
        o.check_button.pressed.emit()
        if u.busy:
            await u.refreshed
        print("live: ",u.status)
        await snap("live")
        scene.queue_free()
        await process_frame
        var reopened=load("res://scenes/main.tscn").instantiate()
        root.add_child(reopened)
        var auto=reopened.get_node("Menu").options.updates
        await process_frame
        await process_frame
        expect(auto.busy or auto.status!="尚未检查更新","startup")
        if auto.busy:
            await auto.refreshed
        print("startup: ",auto.status)
    print("update failures ",errors)
    quit(errors)
