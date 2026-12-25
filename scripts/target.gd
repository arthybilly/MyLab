extends Node3D

signal hit
const Score = preload("res://scripts/score.gd")
var score: Score
const Recording = preload("res://scripts/recording.gd")
var recording: Recording
signal finished
signal ready_to_play
const Presets = preload("res://scripts/presets.gd")
@onready var ball: MeshInstance3D = $Ball
@onready var material: StandardMaterial3D = ball.get_active_material(0).duplicate()
@onready var camera: Camera3D = $"../Camera"
var original: Mesh
var idle_color := Presets.BLUE
var radius := 0.25
var tracking := false
var last_ray := Vector3.FORWARD
var jumped := false
var mode := -1
var data := {}
var distance := 0.0
var velocity := Vector2.ZERO
var desired := Vector2.ZERO
var turn := 0.0
var wait := 0.0
var elapsed := 0.0
var delay := 0.0
var balls := []
var slots := []
var ended := false
var baseline := 0.0
var jump_clock := 0.0
var flight := 0.0
var barrier := MeshInstance3D.new()
var bearing := 0.0
var dwell := 0.0
var appeared := 0.0
var reaction_sum := 0.0
var fastest := INF
var slowest := 0.0
var early := 0
var side := 1
var first_angle := true
var switches := 0
var peak := 0.0

func schedule_jump():
    jump_clock = -randf_range(data.gap_min,data.gap_max)
    peak = randf_range(data.low,data.high) if data.random_jump else data.jump
    flight = sqrt(8.0*peak/data.gravity)

func horizontal_jump(dt: float):
    linear(dt)
    jump_clock += dt
    while jump_clock>=flight:
        var remainder := jump_clock-flight
        schedule_jump()
        jump_clock += remainder
    var phase := maxf(0,jump_clock)/flight
    position.y = baseline+4*peak*phase*(1-phase)

func _ready():
    add_child(barrier)
    barrier.mesh = BoxMesh.new()
    var ink := StandardMaterial3D.new()
    ink.albedo_color = Color("405975")
    barrier.material_override = ink
    original = ball.mesh
    ball.material_override = material
    balls.append(ball)
    for i in 5:
        var extra := MeshInstance3D.new()
        add_child(extra)
        extra.material_override = material
        balls.append(extra)
    home()

func home():
    recording = null
    barrier.hide()
    mode = -1
    position = Vector3(0,1.7,-3)
    tracking = false
    idle_color = Presets.BLUE
    material.albedo_color = idle_color
    radius = 0.25
    ball.mesh = original
    ball.position = Vector3.ZERO
    for b in balls:
        b.visible = b==ball

static func eye_height(id: int, profile: Dictionary) -> float:
    if id==7:
        return 20.0 if profile.random_pos and profile.height>0 else 15.0
    return 20.0 if id in [1,2,3,4,5,8,9,10] else 15.0

func start(id: int, profile: Dictionary):
    recording = null
    data = profile.duplicate()
    barrier.hide()
    dwell = 0
    fastest = INF
    slowest = 0.0
    early = 0
    side = 1
    first_angle = true
    reaction_sum = 0
    switches = 0
    bearing = 0
    mode = id
    score = Score.new() if data.duration in [30,60] else null
    if score:
        score.click_mode = id in Presets.CLICK
        score.track_mode = not score.click_mode
    elapsed = 0
    delay = data.countdown
    ended = false
    distance = 0
    turn = 0
    wait = 0
    tracking = false
    radius = data.size/2
    idle_color = data.tint
    material.albedo_color = idle_color
    camera.position = Vector3(0,eye_height(id,data),0 if id in [6,14] else 25)
    position = camera.position-Vector3(0,0,data.depth)
    var shape: Mesh
    if data.capsule:
        var capsule := CapsuleMesh.new()
        capsule.radius = radius
        capsule.height = data.body_height
        shape = capsule
        if id in [0,4]:
            # Keep the capsule feet 1.7 m below eye level at rest.
            position.y = camera.position.y-1.7+data.body_height/2
    elif data.flat:
        var disk := CylinderMesh.new()
        disk.top_radius = radius
        disk.bottom_radius = radius
        disk.height = 0.002
        shape = disk
    else:
        var sphere := SphereMesh.new()
        sphere.radius = radius
        sphere.height = data.size
        shape = sphere
    for b in balls:
        b.visible = id==3 or b==ball
        b.position = Vector3.ZERO
        b.rotation.x = PI/2 if data.flat else 0.0
        b.mesh = shape
    baseline = position.y
    if mode>=5:
        setup_extra()
    elif mode==4:
        schedule_jump()
        horizontal_jump(0)
    elif mode==3:
        place_six()
    elif mode==2:
        velocity = Vector2.from_angle(randf()*TAU)*data.speed
        desired = velocity
    else:
        linear(0)
    last_ray = -camera.global_basis.z
    update_feedback()

func linear(dt: float):
    var span: float = data.width if mode in [0,4,12,13] else data.height
    if data.reverse and dt>0:
        turn -= dt
        if turn<=0:
            if distance>0:
                distance = 4*span-distance
            turn = data.interval*randf_range(0.65,1.35)
    distance = fposmod(distance+data.speed*dt,4*span)
    var x := pingpong(distance,2*span)-span
    if mode in [0,4,12,13]:
        position.x = x
    else:
        position.y = baseline+x

func wander(dt: float):
    turn -= dt
    if turn<=0:
        turn = data.interval*randf_range(0.65,1.35)
        var angle := velocity.angle()+randf_range(0.75,2.6)*(-1 if randf()<0.5 else 1)
        desired = Vector2.from_angle(angle)*data.speed
        if data.movement==1:
            velocity = desired
        elif data.movement==2:
            desired *= randf_range(0.35,1.0)
            if randf()<0.35:
                wait = randf_range(0.08,0.28)
    if wait>0:
        wait -= dt
        return
    var p := Vector2(position.x,position.y-baseline)
    var bounds := Vector2(data.width,data.height)
    if data.movement==0:
        for axis in 2:
            if absf(p[axis])>bounds[axis]*0.72 and p[axis]*desired[axis]>0:
                desired[axis] *= -1
    velocity = velocity.lerp(desired,1.0-exp(-dt*7))
    p += velocity*dt
    for axis in 2:
        if absf(p[axis])>bounds[axis]:
            p[axis] = pingpong(p[axis]+bounds[axis],2*bounds[axis])-bounds[axis]
            velocity[axis] *= -1
            desired[axis] = velocity[axis]
    position.x = p.x
    position.y = p.y+baseline

func free_at(p: Vector3, skip: int) -> bool:
    for i in 6:
        if i!=skip and balls[i].position.distance_to(p)<Presets.spacing(data)-0.00001:
            return false
    return true

func place_six():
    slots.clear()
    var pitch := Presets.spacing(data)
    var nx := mini(7,1+floori(2*data.width/pitch))
    var ny := mini(5,1+floori(2*data.height/pitch))
    for x in nx:
        for y in ny:
            slots.append(Vector3(lerpf(-data.width,data.width,float(x)/(nx-1)),lerpf(-data.height,data.height,float(y)/(ny-1)),0))
    slots.shuffle()
    for i in 6:
        balls[i].position = slots[i]
        if data.grid:
            var x: float = (i%3-1)*data.width
            if nx%2==0 and ny==2 and i%3==1:
                x = -data.width/(nx-1)
            balls[i].position = Vector3(x,(-1 if i<3 else 1)*data.height,0)
    if not data.grid:
        for i in 6:
            replace(i)

func replace(index: int):
    var old: Vector3 = balls[index].position
    # A point blocks at most four lattice sites. Keep a spare even in dense layouts.
    if not data.grid and slots.size()>=25:
        for attempt in 96:
            var p := Vector3(randf_range(-data.width,data.width),randf_range(-data.height,data.height),0)
            if old.distance_to(p)>data.size and free_at(p,index):
                balls[index].position = p
                return
    slots.shuffle()
    for p in slots:
        if p.distance_to(old)>0.001 and free_at(p,index):
            balls[index].position = p
            return

func aimed(point: Vector3) -> bool:
    return ray_hits(point-camera.global_position,-camera.global_basis.z)

func ray_hits(rel: Vector3,direction: Vector3) -> bool:
    if data.capsule:
        # Minimize squared distance to the ray over the capsule's vertical spine.
        var half: float = data.body_height/2-radius
        var side := Vector3.UP.slide(direction)
        var offset := clampf(-rel.dot(side)/maxf(side.length_squared(),1e-12),-half,half)
        rel += Vector3.UP*offset
    var depth := rel.dot(direction)
    if depth<=0:
        return false
    if data.flat:
        if direction.z>=-0.00001:
            return false
        depth = rel.z/direction.z
    return (rel-direction*depth).length_squared()<=radius*radius

func begin_capture(prefs: Dictionary):
    if score:
        recording = Recording.new(data.duration,6 if mode==3 else 1)
        recording.style(0,prefs)
        recording.sample(self,true)

func register_shot(ok: bool,cost:=25):
    if score:
        score.shot(ok,elapsed,100,cost)
    if recording:
        recording.shot(elapsed,ok,cost)
        recording.sample(self,true)

func shoot() -> bool:
    if mode not in Presets.CLICK or delay>0 or ended or get_tree().paused:
        return false
    if mode>=5:
        if mode==7 and not ball.visible:
            early += 1
            register_shot(false,100)
            next_point()
            return false
        var ok := ball.visible and aimed(ball.global_position)
        register_shot(ok)
        if ok:
            if mode==7:
                var reaction := elapsed-appeared
                reaction_sum += reaction
                fastest = minf(fastest,reaction)
                slowest = maxf(slowest,reaction)
            next_point()
            hit.emit()
        return ok
    var nearest := -1
    var best := INF
    for i in 6:
        var point: Vector3 = balls[i].global_position
        var dist := camera.global_position.distance_squared_to(point)
        if dist<best and aimed(point):
            best = dist
            nearest = i
    register_shot(nearest>=0)
    if nearest<0:
        return false
    replace(nearest)
    if recording:
        recording.discontinuity = true
        recording.sample(self,true)
    hit.emit()
    return true

func visible_hit(rel: Vector3, ray: Vector3) -> bool:
    if mode==12 and ray.z < -0.00001 and absf(ray.x*data.depth*0.5/ray.z)<=data.cover*0.25+absf(ray.x/ray.z)*0.01:
        return false
    return ray_hits(rel,ray)

func trigger_down() -> bool:
    return not data.hold or (Input.mouse_mode==Input.MOUSE_MODE_CAPTURED and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))

func update_feedback():
    if mode<0 or mode in Presets.CLICK:
        return
    tracking = delay<=0 and trigger_down() and visible_hit(ball.global_position-camera.global_position,-camera.global_basis.z)
    material.albedo_color = data.active if tracking and data.feedback else idle_color

func track_span(end: float,dt: float,on: bool):
    if dt<=0:
        return
    if recording:
        recording.track(end,dt,on,not on and score.streak>0)
    score.track(on,dt)

# Bound the distance between probes by half a radius. Refine each crossing
# and send the same chronological spans to the score and 5-second slices.
func integrate_contact(dt: float,from: Vector3,ray: Vector3):
    if dt<=0:
        return
    if not trigger_down() or jumped:
        # No interpolation across a flash. Keep the pre-cut state until the event.
        track_span(elapsed,dt,jumped and trigger_down() and visible_hit(from,last_ray))
        return
    var to := ball.global_position-camera.global_position
    var travel := from.distance_to(to)+last_ray.distance_to(ray)*maxf(from.length(),to.length())
    var steps := clampi(ceili(travel/maxf(0.001,radius*0.5)),1,128)
    var on := visible_hit(from,last_ray)
    var start := 0.0
    for i in range(1,steps+1):
        var f := float(i)/steps
        var now := tracking if i==steps else visible_hit(from.lerp(to,f),last_ray.lerp(ray,f).normalized())
        if now==on:
            continue
        var lo := float(i-1)/steps
        var hi := f
        for j in 16:
            var mid := (lo+hi)*0.5
            if visible_hit(from.lerp(to,mid),last_ray.lerp(ray,mid).normalized())==on:
                lo = mid
            else:
                hi = mid
        var edge := (lo+hi)*0.5
        track_span(elapsed-dt*(1-edge),dt*(edge-start),on)
        on = now
        start = edge
    track_span(elapsed,dt*(1-start),on)

func _process(dt: float):
    if mode<0 or ended:
        return
    if delay>0:
        last_ray = -camera.global_basis.z
        var excess := maxf(0,dt-delay)
        delay = maxf(0,delay-dt)
        if delay<=0:
            ready_to_play.emit()
        if delay>0:
            return
        dt = excess
    if data.duration>0:
        dt = minf(dt,data.duration-elapsed)
    var previous := ball.global_position-camera.global_position
    jumped = false
    elapsed += dt
    if mode>=5:
        tick_extra(dt)
    elif mode==4:
        horizontal_jump(dt)
    elif mode in [0,1]:
        linear(dt)
    elif mode==2:
        wander(dt)
    update_feedback()
    if score and score.track_mode:
        var ray := -camera.global_basis.z
        integrate_contact(dt,previous,ray)
        last_ray = ray
    if mode==9:
        dwell = dwell+dt if tracking else 0.0
        if dwell>=data.dwell:
            switches += 1
            dwell = 0
            next_point()
            if score:
                score.streak = 0.0
            tracking = false
            material.albedo_color = idle_color
    if recording:
        recording.sample(self,elapsed>=data.duration)
    if data.duration>0 and elapsed>=data.duration:
        ended = true
        finished.emit()

func setup_extra():
    match mode:
        5,8,9,10:
            next_point()
            turn = data.interval
        7:
            next_point()
        11,12,13:
            position.x = -data.width
            if mode==12:
                barrier.position = Vector3(data.width,0,data.depth/2)
                barrier.scale = Vector3(data.cover/2,12,0.02)
                barrier.show()
            elif mode==13:
                data.reverse = true

func next_point():
    jumped = true
    if recording:
        recording.discontinuity = true
    if mode==7:
        ball.hide()
        if data.random_pos:
            position.x = randf_range(-data.width,data.width)
            position.y = camera.position.y+randf_range(-data.height,data.height)
        appeared = elapsed+randf_range(data.wait_min,data.wait_max)
    elif mode in [6,14]:
        if mode==6:
            var span: float = randf_range(data.angle_min,data.angle_max) if data.random_angle else data.angle
            if data.random_side:
                side = -1 if randf()<0.5 else 1
            bearing = span*side*0.5 if first_angle and not data.random_angle and not data.random_side else wrapf(bearing+span*side,-180,180)
            first_angle = false
            side *= -1
        else:
            bearing += randf_range(data.angle,180)*(1 if randf()<0.5 else -1)
        position = camera.position+Vector3.FORWARD.rotated(Vector3.UP,deg_to_rad(bearing))*data.depth
    else:
        var old := position
        for i in 40:
            position.x = randf_range(-data.width,data.width)
            position.y = baseline+randf_range(-data.height,data.height)
            if position.distance_to(old)>data.size:
                break
        if mode in [8,10]:
            velocity = Vector2.from_angle(randf_range(0,TAU))*data.speed

    if recording and mode in [5,6,7,8,14]:
        recording.sample(self,true)

func tick_extra(dt: float):
    match mode:
        7:
            if elapsed>=appeared:
                ball.show()
        8,10:
            if mode==10:
                turn -= dt
                if turn<=0:
                    turn += data.interval
                    next_point()
            var p := Vector2(position.x,position.y-baseline)+velocity*dt
            var bounds := Vector2(data.width,data.height)
            for axis in 2:
                if absf(p[axis])>bounds[axis]:
                    if fposmod(p[axis]+bounds[axis],4*bounds[axis])>2*bounds[axis]:
                        velocity[axis] *= -1
                    p[axis] = pingpong(p[axis]+bounds[axis],2*bounds[axis])-bounds[axis]
            position.x = p.x
            position.y = p.y+baseline
        11:
            var w: float = TAU/data.interval
            var travel: float = data.speed*(0.6*elapsed-0.4*sin(w*elapsed)/w)
            position.x = pingpong(travel,2*data.width)-data.width
        12,13:
            linear(dt)
            if mode==12:
                barrier.position.x = -position.x

func direction_hint() -> String:
    if mode not in [6,14] or delay>0:
        return ""
    var local := camera.to_local(position)
    var angle := rad_to_deg(atan2(local.x,-local.z))
    if absf(angle)<camera.fov*0.45:
        return ""
    return "向左  ◀  %d°"%absf(angle) if angle<0 else "%d°  ▶  向右"%angle
