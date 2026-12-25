extends SceneTree
const L = preload("res://scripts/presets.gd")
const R = preload("res://scripts/records.gd")
var fails := 0
var m
func _initialize():
    run.call_deferred()
func check(ok,what):
    if not ok:
        print("FAIL ",what)
        fails+=1
func has_watch():
    for b in m.results.box.find_children("*","Button",true,false):
        if b.text=="训练回放":
            return true
    return false
func snap(label):
    for i in 17:
        await process_frame
    if DisplayServer.get_name()!="headless":
        await RenderingServer.frame_post_draw
        root.get_texture().get_image().save_png("res://builds/check100/"+label+".png")
func run():
    if not OS.get_user_data_dir().replace("\\","/").contains("/check100/"):
        quit(2)
        return
    var cfg=ConfigFile.new()
    cfg.set_value("6","angle",90.0)
    cfg.set_value("7","size",0.6)
    cfg.save(L.PATH)
    var prevlib=L.new()
    check(prevlib.profiles[6].angle==90 and not prevlib.profiles[6].random_angle and not prevlib.profiles[7].random_pos,"old presets")
    root.size=Vector2i(1280,720)
    var scene=load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    m=scene.get_node("Menu")
    var t=m.target
    var p=m.projects
    check(scene.get_node("Room/Ceiling").position.y>40 and scene.get_node("Room/Ceiling").position.y<41,"room")
    await snap("home100")
    m.show_page("projects")
    check(p.previews.size()==15,"count")
    p.filter(4)
    check(p.previews.size()==5,"category")
    await snap("projects")
    p.query="360"
    p.populate()
    check(p.previews.size()==1,"search")
    p.query=""
    p.filter(0)
    for id in 15:
        print("mode ",id)
        p.edit(id,true)
        var groups={}
        for level in 4:
            p.level_buttons[level].pressed.emit()
            check(L.validate(id,p.draft)=="" and p.level_buttons[level].button_pressed,"level "+str(id)+" "+str(level))
            groups[R.group(id,p.draft)]=true
        check(groups.size()==4,"groups")
        p.fields.size.value=0.45
        check(p.level_text.text=="自定义","custom")
        p.choose_level(2)
        if id in [6,7]:
            await snap("options"+str(id))
        if id==14:
            p.fields.angle.value=65
            await snap("config")
        p.save(false)
        if id==14:
            check(L.new().profiles[id].angle==65,"saved angle")
        var d=L.defaults(id)
        check(L.validate(id,d)=="","defaults")
        var expected=[15,20,20,20,20,20,15,20,20,20,20,15,15,15,15][id]
        if id==7:
            var fixed=d.duplicate()
            fixed.random_pos=false
            m.begin_builtin(id,fixed)
            t._process(3)
            check(m.camera.position.y==15 and t.position.y==15 and t.ball.visible,"fixed reaction")
        if id in [0,4]:
            var capsule=d.duplicate()
            capsule.capsule=true
            capsule.body_height=2.0
            m.begin_builtin(id,capsule)
            check(abs(t.position.y-expected+0.7)<.001,"feet offset")
            if id==4:
                t.horizontal_jump(-t.jump_clock+t.flight/2)
                check(abs(t.position.y-t.baseline-t.peak)<.001,"jump apex")
                t.horizontal_jump(t.flight/2)
                check(abs(t.position.y-t.baseline)<.001,"landing")
        m.begin_builtin(id,d)
        check(m.camera.position.y==expected and t.baseline==expected,"spawn "+str(id))
        if id in [0,3]:
            await snap("height"+str(expected))
        if id==7:
            check(not t.ball.visible and not t.shoot(),"early")
            check(t.score.points==-100 and t.early==1,"penalty")
            t._process(t.appeared+.25)
        if id==6:
            for i in 100:
                var was=t.bearing
                t.next_point()
                var angle=abs(wrapf(t.bearing-was,-180,180))
                check(angle>=44.999 and angle<=120.001,"angle")
        if id in L.CLICK:
            m.camera.look_at(t.ball.global_position)
            var prev=t.ball.global_position
            check(t.shoot() and t.score.hits==1,"shoot "+str(id))
            if id!=7:
                check(prev.distance_to(t.ball.global_position)>.01,"next")
            if id==14:
                check(abs(m.camera.position.distance_to(t.position)-d.depth)<.001,"radius")
        if id==9:
            m.camera.look_at(t.position)
            t._process(.4)
            check(t.switches==1,"switch")
        if id==12:
            check(t.barrier.global_position.y==15,"cover height")
            await snap("cover")
            t.distance=6
            t._process(0)
            check(t.aimed(t.ball.global_position),"behind cover")
            check(not t.tracking and t.barrier.visible,"blocked")
            t.distance=0
            m.camera.look_at(Vector3(-6,15,15))
            t._process(.001)
            check(t.tracking,"clear")
        for i in 300:
            t._process(1.0/60)
            if expected==15:
                check(t.position.y==15,"horizontal height")
            elif id==4:
                check(t.position.y>=20 and t.position.y<=20+t.peak+.001,"jump height")
            else:
                for b in t.balls:
                    if b.visible:
                        check(abs(b.global_position.y-20)<=d.height+.001,"vertical extent")
            if abs(t.position.x)>30 or t.position.y<0 or abs(t.position.z)>30:
                check(false,"out")
                break
        t.elapsed=59.99
        t._process(.02)
        check(m.page=="results" and m.results.latest.id==id,"result")
        if id==7:
            check(abs(m.results.latest.reaction-250)<1 and m.results.latest.early==1 and abs(m.results.latest.fastest-250)<1 and abs(m.results.latest.slowest-250)<1,"reaction")
            await snap("reaction")
        check(R.snapshot(m.results.latest)==d,"snapshot")
        var rec=m.results.latest
        check(rec.slices.size()==12 and not rec.movie and m.results.replay_stream,"60s slices")
        check(has_watch(),"settlement playback button")
        m.results.watch.emit()
        check(m.playback!=null and paused and m.playback.cam.current,"playback")
        m.playback.toggle_play()
        m.playback.slider.value=1.5
        check(m.playback.clock==1.5 and not m.playback.playing,"seek")
        m.playback.seek(60)
        check(not m.playback.playing,"end")
        m.playback.seek(.25)
        check(m.playback.cam.fov==m.camera.fov,"fov")
        m.close_playback()
        check(m.camera.current and m.page=="results","back")
        m.results.watch.emit()
        check(m.playback!=null,"watch twice")
        m.close_playback()
        if id==0:
            m.restart_run()
            check(not m.results.replay_stream,"restart releases stream")
            m.show_page("home")
        m.results.params()
        m.results.train()
        check(t.mode==id and t.elapsed==0 and m.camera.position.y==expected,"replay")
        m.show_page("home")
        d.duration=0
        m.begin_builtin(id,d)
        t._process(.4)
        check(t.score==null and m.camera.position.y==expected,"unlimited")
        m.show_page("home")
        m.show_page("projects")
    var recording=preload("res://scripts/recording.gd").new(30,1)
    recording.track(5.5,1,true,false)
    recording.track(5.6,.1,false,true)
    var slices=recording.breakdown(false)
    check(slices[0]==[50,10.0,0] and slices[1]==[50,10.0,1],"split 5 seconds")
    p.edit(0,true)
    p.fields.duration.item_selected.emit(0)
    p.save(false)
    check(L.new().profiles[0].duration==30,"30s saved")
    for id in 15:
        var d=L.defaults(id)
        var group=R.group(id,d)
        d.duration=30
        check(group!=R.group(id,d) and R.difficulty(id,d)=="普通","30s group")
        m.begin_builtin(id,d)
        for frame in 1801:
            if not t.ended:
                if id==0:
                    m.camera.look_at(t.position+Vector3(0,0.38*sin(frame/9.0),0))
                if id in L.CLICK and frame%43==0:
                    m.camera.look_at(t.ball.global_position)
                    t.shoot()
                t._process(1.0/60)
        var rec=m.results.latest
        check(rec.time==30 and rec.duration==30 and rec.slices.size()==6,"30s result")
        var total=0
        for row in rec.slices:
            total+=row[0]
        check(maxi(0,total)==rec.score,"points")
        var file=FileAccess.open(rec.file,FileAccess.READ)
        var header=file.get_var(false)
        check(not header.movie and file.get_var(false)==d and file.get_position()==file.get_length(),"only stats and config")
        file.close()
        check(m.results.replay_stream.times.size()>1750 and t.recording==null,"memory only")
        if id==0:
            await snap("slices")
        m.watch_record()
        m.playback.toggle_play()
        m.playback.seek(10.25)
        check(m.playback.index>0 and m.playback.clock==10.25,"seek back")
        if id==0:
            await snap("playback")
            var player=m.playback
            player.toggle.pressed.emit()
            await process_frame
            await process_frame
            check(player.clock>10.25,"moving clock")
            player.toggle.pressed.emit()
            var stop=player.clock
            await process_frame
            check(stop==player.clock,"pause")
            player.slider.value=3.0
            check(abs(player.clock-3)<.001 and player.index<200,"seek backward")
            player.seek(30)
            player.toggle_play()
            check(player.playing and player.clock==0,"restart playback")
        m.close_playback()
        if id==0:
            m.results.history()
            check(m.results.duration==30 and not m.results.replay_stream,"history releases stream")
            await snap("history30")
            m.results.summary(rec,true)
            await snap("detail30")
            m.results.back()
            m.results.back()
            m.watch_record()
            check(m.results.view=="done" and not has_watch() and not m.playback,"history back no replay")
        m.show_page("home")
        check(not m.results.replay_stream,"home releases stream")
    var old_path="res://builds/check100/with_movie.run"
    var checksum=FileAccess.get_sha256(old_path)
    var old_file=FileAccess.open(old_path,FileAccess.READ)
    var old_record=old_file.get_var(false)
    old_record.file=old_path
    var old_config=R.snapshot(old_record)
    check(old_record.movie and old_config,"legacy record with movie")
    m.open_history(old_record.id,old_config)
    m.results.summary(old_record,true)
    m.watch_record()
    check(not has_watch() and not m.playback,"old replay hidden")
    check(FileAccess.get_sha256(old_path)==checksum,"old file unchanged")
    m.show_page("home")
    var legacy_file=FileAccess.open("res://builds/check100/legacy.run",FileAccess.READ)
    var legacy=legacy_file.get_var(false)
    legacy.file="res://builds/check100/legacy.run"
    var config=R.snapshot(legacy)
    check(config and legacy.group==R.group(legacy.id,config),"old score")
    m.show_page("workshop")
    m.workshop.open(1)
    var e=m.workshop.editor
    var data=e.project_data("cube")
    check(data.cube_room and data.objects[0].size[0]==60 and data.objects[2].size[1]==40 and R.Store.validate(data),"cube")
    var old=R.Store.read_file("res://builds/check08/legacy.json")
    check(R.Store.write("old",old)=="","write")
    var path=R.Store.DIR+"old.json"
    var sha=FileAccess.get_sha256(path)
    var original=R.Store.read_file(path)
    var migrated=R.Store.read("old")
    check(migrated.objects.slice(6)==original.objects.slice(6) and migrated.room_height==40 and migrated.objects[1].pos[1]==40.1,"migration")
    check(FileAccess.get_sha256("user://room_backups_091/old.json."+sha+".bak")==sha,"backup")
    check(R.Store.read_file(path)==migrated and R.Store.read("old")==migrated,"persist")
    data.erase("room_height")
    data.objects[1].pos[1]=60.1
    data.objects[2].size[1]=60
    check(R.Store.write("v09",data)=="","v09 save")
    check(R.Store.read("v09").objects[2].size[1]==40,"old 60m")
    m.workshop.open(1,"legacy",migrated)
    e=m.workshop.editor
    check(e.cube_room and e.factory.room.get_shader_parameter("ceiling")==40,"legacy")
    m.show_page("home")
    await process_frame
    print("V10 failures ",fails)
    quit(fails)

