extends RefCounted

const Data = preload("res://workshop/motion_data.gd")
const Collision = preload("res://workshop/motion_collision.gd")
const STEP = 1.0/120
var m: Dictionary
var arena: Collision
var query: PhysicsShapeQueryParameters3D
var rng := RandomNumberGenerator.new()
var basis: Basis
var origin: Vector3
var bounds: Vector3
var allowed: Vector3
var point := Vector3.ZERO
var direction := Vector3.RIGHT
var wanted := Vector3.RIGHT
var velocity := 0.0
var goal := 0.0
var vertical := 0.0
var turn_left := 0.0
var speed_left := 0.0
var wait := 0.0
var pending := 0.0
var done := false
var braking := false
var seed_value: int
var launch := false

func setup(obj,world: Collision) -> String:
    m = obj.motion.duplicate()
    var error := Data.issue(m,obj)
    if error or m.type==0:
        done = true
        return error
    arena = world
    query = world.query(obj)
    seed_value = obj.uid*19349663+7919
    basis = Data.frame(m)
    origin = Data.center(m,obj.position)
    bounds = Data.limits(m,obj).max(Vector3.ZERO)
    allowed = Data.mask(m) if m.type==2 else Vector3.RIGHT
    reset()
    return ""

func reset(life:=0):
    rng.seed = seed_value+life*104729
    done = false
    braking = false
    wait = 0
    pending = 0
    point = Vector3.ZERO
    direction = Vector3.LEFT if m.reverse else Vector3.RIGHT
    if m.type==2:
        direction = random_unit()
    elif m.type==3:
        point.x = bounds.x if m.reverse else -bounds.x
    else:
        point.x = bounds.x*(m.initial/50.0-1)
    wanted = direction
    launch = m.type==3
    vertical = 0
    set_speed()
    velocity = 0.0 if m.ease else goal
    schedule()

func position() -> Vector3:
    return origin+basis*point

func set_speed():
    goal = rng.randf_range(m.low,m.high) if m.variable else m.speed
    speed_left = m.interval

func schedule():
    turn_left = rng.randf_range(m.short,m.long)

func random_unit() -> Vector3:
    var v := Vector3(rng.randfn(),rng.randfn(),rng.randfn())*allowed
    return v.normalized() if v.length_squared()>0.000001 else allowed.normalized()

func turn():
    schedule()
    if m.type==2 and allowed.length_squared()>1:
        var ortho := random_unit().slide(direction)
        if ortho.length_squared()<0.000001:
            var fallback := Vector3.RIGHT if allowed.x and absf(direction.x)<0.9 else Vector3.UP if allowed.y and absf(direction.y)<0.9 else Vector3.BACK
            ortho = fallback.slide(direction)
        ortho = ortho.normalized()
        var a := deg_to_rad(rng.randf_range(m.min_angle,m.max_angle))
        wanted = (direction*cos(a)+ortho*sin(a)).normalized()
    else:
        wanted = -direction
    var smooth: bool = m.type==2 and (m.style==0 or (m.style==3 and rng.randf()<0.5))
    if m.ease and not smooth:
        braking = true
    elif not smooth or direction.dot(wanted)<-0.999:
        direction = wanted
    var probability: float = m.chance
    if m.type==2 and m.style==2:
        probability = 100
    if rng.randf()*100<probability:
        wait = rng.randf_range(m.pause_min,m.pause_max)
        velocity = 0
        direction = wanted
        braking = false

func advance(dt: float) -> Vector3:
    pending += dt
    while pending+1e-9>=STEP and not done:
        pending -= STEP
        step(STEP)
    if done:
        pending = 0
    return position()

func step(dt: float):
    if wait>0:
        wait -= dt
        return
    if launch:
        vertical = sqrt(2*m.gravity*maxf(0,m.jump-point.z))
        launch = false
    if m.variable:
        speed_left -= dt
        if speed_left<=0:
            set_speed()
    if m.type!=3 and m.turn!=0:
        turn_left -= dt*velocity if m.turn==2 else dt
        if turn_left<=0 and not braking:
            turn()
            if wait>0:
                return
    if braking:
        velocity = move_toward(velocity,0,m.brake*dt)
        if velocity==0:
            direction = wanted
            braking = false
    else:
        if m.type==2 and direction!=wanted:
            direction = direction.slerp(wanted,1.0-exp(-9*dt)).normalized()
        var desired := goal
        if m.ease and m.type==1 and m.loop==0:
            desired = minf(goal,sqrt(maxf(0.0001,2*m.brake*(bounds.x-point.x*direction.x))))
        velocity = move_toward(velocity,desired,(m.accel if desired>velocity else m.brake)*dt) if m.ease else desired
    var travel := direction*velocity*dt
    if m.type==3:
        travel.z = vertical*dt-0.5*m.gravity*dt*dt
        vertical -= m.gravity*dt
    move_swept(travel)

func land():
    vertical = 0
    if not m.continuous:
        done = true
        return
    wait = m.dwell+(rng.randf_range(m.pause_min,m.pause_max) if m.jitter else 0.0)
    launch = true

func move_swept(delta: Vector3):
    # Clip each leg at the first range face before sweeping it against the scene.
    for bounce in 8:
        if delta.length_squared()<1e-14:
            return
        var edge := -1
        var t := 1.0
        for i in 3:
            if allowed[i]==0 or absf(delta[i])<1e-9:
                continue
            var part := (signf(delta[i])*bounds[i]-point[i])/delta[i]
            if part<=t:
                t = maxf(part,0)
                edge = i
        if m.type==3 and delta.z<0 and point.z+delta.z*t<=0:
            edge = 2
            t = clampf(-point.z/delta.z,0,1)
        var contact := arena.sweep(query,position(),basis*(delta*t))
        if contact:
            point += delta*t*contact.fraction
            if m.type==3 and point.z<0.002:
                point.z = 0
            var normal: Vector3 = basis.transposed()*contact.normal
            delta *= 1.0-t*contact.fraction
            if m.type==3 and absf(normal.z)>0.55:
                if normal.z>0:
                    land()
                    return
                vertical = -absf(vertical)
                delta.z = -absf(delta.z)
                continue
            if m.type==2:
                normal = (normal*allowed).normalized()
                if normal.length_squared()>0.5:
                    direction = direction.bounce(normal).normalized()
                else:
                    direction = -direction
            else:
                direction = -direction
            wanted = direction
            braking = false
            var z := delta.z
            delta = direction*(delta*allowed).length()
            if m.type==3:
                delta.z = z
            continue
        point += delta*t
        if edge<0:
            return
        if m.type==3 and edge==2:
            point.z = 0
            land()
            return
        point[edge] = signf(delta[edge])*bounds[edge]
        delta *= 1.0-t
        if m.type==1 and m.loop==1:
            done = true
            return
        if m.type==1 and m.loop==2:
            point.x *= -1
        else:
            direction[edge] *= -1
            wanted = direction
            delta[edge] *= -1
            braking = false
        if m.type==1 and m.dwell>0:
            wait = m.dwell
            return
