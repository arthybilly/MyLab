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
        root.get_texture().get_image().save_png("res://builds/about/"+key+".png")
func run():
    if not OS.get_user_data_dir().replace("\\","/").contains("/about/"):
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
    m.show_page("settings")
    o.nav[7].pressed.emit()
    await snap("about")
    o.change(0.15,"sens")
    expect(o.tab==7 and not o.about_panel,"about")
    var support
    var notices
    for b in o.body.find_children("*","Button",true,false):
        if b.text.strip_edges()=="支持开发者":
            support=b
        if b.text.strip_edges()=="第三方组件声明":
            notices=b
    support.pressed.emit()
    await snap("support")
    var img=o.about_panel.find_children("*","TextureRect",true,false)[0]
    expect(img.texture.get_width()==1210 and img.texture.get_height()==1210,"original dimensions")
    var esc=InputEventKey.new()
    esc.keycode=KEY_ESCAPE
    esc.pressed=true
    m._input(esc)
    expect(not o.about_panel and o.settings_stack.visible and o.draft.sens==0.15,"return")
    notices.pressed.emit()
    await snap("notices")
    var viewer=o.about_panel.get_child(-1)
    print("notice length ",viewer.text.length())
    expect(viewer.text.contains("Godot Engine") and viewer.text.length()>10000,"license")
    o.about_panel.get_child(0).get_child(1).pressed.emit()
    expect(not o.about_panel and o.tab==7,"back button")
    o.select_tab(6)
    expect(o.check_button.visible,"update")
    m.show_page("home")
    await process_frame
    print("About failures ",errors)
    quit(errors)
