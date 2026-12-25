extends RefCounted

# One data stream per completed built-in session. Sample flags describe
# visibility, hit feedback and discontinuities from the preceding sample.
const VISIBLE = 1
const LIT = 2
const CUT = 4
var times := PackedFloat32Array()
var poses := PackedVector3Array()
var centers := PackedVector3Array()
var flags := PackedByteArray()
var slices := []
var discontinuity := false
var count := 1
var next_time := 0.0
var pending_time := -1.0
var pending_center := Vector3.ZERO
var pending_pose := Vector3.ZERO
var styles := []

func _init(seconds: int,targets: int):
    count = targets
    for i in range(0,seconds,5):
        slices.append({"points":0.0,"contact":0.0,"miss":0,"hits":0})

func style(at: float,prefs: Dictionary):
    var d := {}
    for key in ["opacity","outline","edge","stroke","tint","shape","ring","gap","weight","arm","center","radius"]:
        d[key] = prefs[key]
    if not styles or styles[-1].prefs!=d:
        styles.append({"at":at,"prefs":d})

func sample(t,force:=false):
    var state := (VISIBLE if t.ball.visible else 0) | (LIT if t.tracking and t.data.feedback else 0)
    var pose := Vector3(t.camera.rotation.x,t.camera.rotation.y,t.camera.fov)
    var center: Vector3 = t.ball.global_position
    # Retain skipped corners before a reversal or teleport. Straight runs
    # keep the regular 120 Hz budget; six-target replacements force samples.
    if pending_time>=0 and count==1:
        var fraction := (pending_time-times[-1])/maxf(0.000001,t.elapsed-times[-1])
        var estimate := centers[-1].lerp(center,fraction)
        var prior := poses[-1]
        var yaw_error := angle_difference(pending_pose.y,lerp_angle(prior.y,pose.y,fraction))
        var pitch_error := pending_pose.x-lerpf(prior.x,pose.x,fraction)
        if discontinuity or pending_center.distance_squared_to(estimate)>0.00000025 or maxf(absf(yaw_error),absf(pitch_error))>deg_to_rad(0.05):
            times.append(pending_time)
            poses.append(pending_pose)
            flags.append(flags[-1]&3)
            centers.append(pending_center)
            force = true
        pending_time = -1.0
    if not force and not discontinuity and t.elapsed+1e-9<next_time and flags and state==(flags[-1]&3):
        if count==1:
            pending_time = t.elapsed
            pending_center = center
            pending_pose = pose
        return
    times.append(t.elapsed)
    poses.append(pose)
    flags.append(state | (CUT if discontinuity else 0))
    for i in count:
        centers.append(t.balls[i].global_position)
    discontinuity = false
    next_time = (floor(t.elapsed*120.0+0.00001)+1.0)/120.0

func shot(at: float,ok: bool,cost: int):
    var s: Dictionary = slices[mini(slices.size()-1,floori(at/5.0))]
    s.points += 100 if ok else -cost
    if ok:
        s.hits += 1
    else:
        s.miss += 1

func track(end: float,dt: float,on: bool,lost: bool):
    var start := maxf(0,end-dt)
    var i := mini(slices.size()-1,floori(start/5))
    if lost:
        slices[i].miss += 1
    if on:
        while start<end and i<slices.size():
            var stop := minf(end,(i+1)*5.0)
            slices[i].contact += stop-start
            slices[i].points += 100*(stop-start)
            start = stop
            i += 1

func breakdown(click: bool) -> Array:
    var result := []
    var total := 0.0
    var previous := 0
    for s in slices:
        total += s.points
        var rate: float = 100.0*s.hits/maxi(1,s.hits+s.miss) if click else s.contact*20.0
        result.append([roundi(total)-previous,rate,s.miss])
        previous = roundi(total)
    return result

func pack() -> Dictionary:
    return {"times":times,"poses":poses,"centers":centers,"flags":flags,"styles":styles,"count":count}

static func valid(d: Dictionary,r: Dictionary) -> bool:
    if not (d.get("times") is PackedFloat32Array and d.get("poses") is PackedVector3Array and d.get("centers") is PackedVector3Array and d.get("flags") is PackedByteArray and d.get("styles") is Array):
        return false
    var n: int = d.times.size()
    if d.get("count")!=(6 if r.id==3 else 1) or n<2 or d.styles.is_empty() or d.poses.size()!=n or d.flags.size()!=n or d.centers.size()!=n*d.count:
        return false
    return d.times[0]==0 and absf(d.times[-1]-r.time)<0.01
