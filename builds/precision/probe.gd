extends SceneTree
const P=preload("res://ui/preferences.gd")
const L=preload("res://scripts/presets.gd")
func _initialize():
    run.call_deferred()
func run():
    if not OS.get_user_data_dir().replace("\\","/").contains("/precision/"):
        quit(2)
        return
    var scene=load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    await process_frame
    var m=scene.get_node("Menu")
    var c=m.camera
    var t=m.target
    t.set_process(false)
    Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
    print("default ",P.read().fov," captured ",Input.mouse_mode)
    for i in 4:
        m.saved.source=i
        m.saved.sens=[0.1,2.0,0.5,1.5][i]
        m.apply_settings()
        c.rotation=Vector3.ZERO
        var e=InputEventMouseMotion.new()
        e.screen_relative=Vector2(1000,-200)
        c._unhandled_input(e)
        print("input ",i," ",c.rotation_degrees)
    c.rotation=Vector3.ZERO
    for f in [80,103,110]:
        c.fov=f
        var err=0.0
        for r in [4.0/3,16.0/9,21.0/9]:
            err=maxf(err,abs(P.convert(P.convert(f,1/r),r)-f))
        print("FOV ",f," vfov ",P.convert(f,9.0/16)," conversion error ",err," proj px error ",abs(c.unproject_position(c.global_position+Vector3(2,0,-10)).x-640-128/tan(deg_to_rad(f*0.5))))
    c.fov=103
    var d=L.defaults(0)
    d.merge({"duration":30,"countdown":0,"reverse":false,"hold":false,"speed":4.0,"width":3.0,"size":0.5,"body_height":1.7},true)
    for shape in 3:
        d.flat=shape==1
        d.capsule=shape==2
        t.start(0,d)
        var bad=0
        for j in 36:
            for radius in [0.249,0.251]:
                var v=Vector2.from_angle(j*TAU/36)*radius
                var p=Vector3(v.x,v.y+sign(v.y)*0.6 if shape==2 else v.y,-10)
                if t.aimed(c.global_position+p)!=(radius<0.25):
                    bad+=1
        print("shape ",shape," errors ",bad,"/72")
    d.capsule=false
    for fps in [60,144,240,360]:
        t.start(0,d)
        c.rotation=Vector3.ZERO
        t.begin_capture(m.saved)
        var maxerr=0.0
        var score=load("res://scripts/score.gd").new()
        var path=[]
        for k in range(1,12*fps+1):
            var time=k/float(fps)
            t._process(1.0/fps)
            path.append(t.ball.global_position)
            maxerr=maxf(maxerr,abs(t.position.x-(3-abs(fposmod(4*time,12)-6))))
            score.track(k<=fps*6,1.0/fps)
        var pb=load("res://ui/playback.gd").new()
        root.add_child(pb)
        pb.setup(scene,{"id":0,"title":"probe","time":12.0},d,t.recording.pack())
        var pe=0.0
        for j in path.size():
            pb.seek((j+1)/float(fps))
            pe=maxf(pe,path[j].distance_to(pb.actor.ball.global_position))
        print("fps ",fps," movement err ",maxerr," points6s ",score.value()," crossing ",t.score.value()," contact ",t.score.contact," samples ",t.recording.times.size()," playback err ",pe)
        pb.free()
    d.speed=3.7
    for fps in [60,144,240,360]:
        var results=[]
        var vertical_err=0.0
        for start in [0.013,0.071,0.141]:
            t.start(1,d)
            t.data.height=3.0
            t.distance=start
            for k in range(1,12*fps+1):
                t._process(1.0/fps)
                vertical_err=maxf(vertical_err,abs(t.position.y-t.baseline-(3-abs(fposmod(start+3.7*k/float(fps),12)-6))))
            results.append(t.score.value())
        print("vertical ",fps," maxerr ",vertical_err," scores ",results)
    var click=load("res://scripts/score.gd").new()
    for j in 10:
        click.shot(j<7,j)
    print("click ",click.value())
    var hits=0
    for hz in [60,144,240,360]:
        d.speed=40.0
        d.size=0.1
        t.start(0,d)
        for k in roundi(0.15*hz):
            t._process(1.0/hz)
        print("fast crossing ",hz," contact ",t.score.contact)
        if abs(t.score.contact-0.0025)<0.00001:
            hits+=1
    print("fast cases ",hits)
    # Aim continuously at a fixed target, then sweep across it in one frame.
    d.speed=0.0
    d.size=0.5
    t.start(0,d)
    t.position.x=0
    t.distance=d.width
    c.rotation.y=-0.06
    t.last_ray=-c.global_basis.z
    c.rotation.y=0.06
    t._process(0.016)
    print("sweep contact ",t.score.contact)
    assert(t.score.contact>0 and t.score.contact<0.016)
    quit()

