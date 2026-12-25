extends RefCounted

const PATH = "user://settings.cfg"
const FOV_MIN = 80.0
const FOV_MAX = 110.0
const DELTA = 4
const YAW = [1.0,0.022,0.07,0.022]
const LIMITS = [0,60,120,144,165,240,360,-1]
const MENU_LIMITS = [0,30,60,120]
const KEYS = ["pause","release","restart","fullscreen","stats"]
const DEFAULTS = {
    "auto_update_check":true,
    "source":0,"sens":0.1,"horizontal":1.0,"vertical":1.0,"invert":false,"dpi":800,
    "delta_sens":1.0,"other_sens":0.1,"delta_fov":103.0,"mdc":1.33,
    "fov":103.0,"axis":0,"preset":0,
    "shape":0,"tint":Color.WHITE,"opacity":100,"arm":6,"weight":2,"gap":4,
    "center":true,"ring":false,"radius":3,"outline":true,"stroke":1,"edge":Color.BLACK,
    "mode":0,"resolution":"自动","vsync":true,"limit":0,"cap":180,"menu_cap":0,
    "aa":0,"brightness":100,"live_score":true,"fps":false,"frametime":false,"blur":true,
    "master":75,"click":40,"hit":35,"cue":50,"mute":true,
    "pause":KEY_ESCAPE,"release":KEY_ALT,"restart":KEY_R,"fullscreen":KEY_F11,"stats":KEY_F3
}

static func read() -> Dictionary:
    var data := DEFAULTS.duplicate()
    var cfg := ConfigFile.new()
    if cfg.load(PATH) != OK:
        return data
    if cfg.has_section("preferences"):
        for k in data:
            var value = cfg.get_value("preferences",k,data[k])
            if typeof(value) == typeof(data[k]):
                data[k] = value
    elif cfg.has_section("settings"):
        data.sens = float(cfg.get_value("settings","0",0.1))
        data.fov = float(cfg.get_value("settings","1",DEFAULTS.fov))
        data.radius = int(cfg.get_value("settings","2",3))
        data.tint = [Color.WHITE,Color.CYAN,Color.GREEN,Color.YELLOW,Color.RED][clampi(cfg.get_value("settings","3",0),0,4)]
        data.outline = cfg.get_value("settings","4",true)
    const MAX_INDEX = {"source":DELTA,"axis":1,"preset":2,"shape":3,"mode":2,"limit":7,"menu_cap":3,"aa":3}
    for k in MAX_INDEX:
        if data[k] < 0 or data[k] > MAX_INDEX[k]:
            data[k] = 0
    data["delta_sens" if data.source==DELTA else "other_sens"] = data.sens
    data.fov = clampf(data.fov,FOV_MIN,FOV_MAX)
    data.delta_fov = clampf(data.delta_fov,60,120)
    data.mdc = clampf(data.mdc,0,5)
    return data

static func write(data: Dictionary) -> bool:
    var cfg := ConfigFile.new()
    for k in data:
        cfg.set_value("preferences",k,data[k])
    return cfg.save(PATH) == OK

static func sensitivity(d: Dictionary) -> float:
    if d.source != DELTA:
        return d.sens * YAW[d.source]
    # PC hip-fire estimate. Source FOV uses a 16:9 reference, independent
    # of the MyLab viewport. The zero-coefficient limit avoids 0/0.
    var factor := tan(deg_to_rad(d.get("delta_fov",103.0))*0.5)
    var base := float(d.get("mdc",1.33))*9.0/16.0
    var scale := factor if base==0 else atan(base*factor)/atan(base)
    return d.sens*0.01*scale

static func aspect(d: Dictionary, viewport: Viewport) -> float:
    if d.mode == 0 and d.resolution != "自动":
        var parts = d.resolution.split(" × ")
        if parts.size()==2 and int(parts[1])>0:
            return float(parts[0])/float(parts[1])
    if d.mode != 0 or viewport.get_window().mode != Window.MODE_WINDOWED:
        var screen := DisplayServer.screen_get_size(viewport.get_window().current_screen)
        if screen.x>0 and screen.y>0:
            return float(screen.x)/screen.y
    var size := viewport.get_visible_rect().size
    return size.x/size.y if size.x>0 and size.y>0 else 16.0/9.0

static func convert(angle: float, factor: float) -> float:
    return rad_to_deg(2.0*atan(tan(deg_to_rad(angle)*0.5)*factor))

static func key_name(code: int) -> String:
    return "Esc" if code == KEY_ESCAPE else OS.get_keycode_string(code)

