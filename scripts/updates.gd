extends HTTPRequest

signal refreshed
var repo := str(ProjectSettings.get_setting("updates/repository",""))
var current := str(ProjectSettings.get_setting("application/config/version"))
var busy := false
var status := "尚未检查更新"
var tag := ""
var notes := ""

func _ready():
    process_mode = Node.PROCESS_MODE_ALWAYS
    timeout = 10.0
    body_size_limit = 2097152
    max_redirects = 0
    request_completed.connect(receive)
    if not configured():
        status = "暂未绑定 GitHub 发布仓库，当前版本可离线使用。"

func configured() -> bool:
    var pattern := RegEx.new()
    pattern.compile("^[a-zA-Z0-9-]+/[a-zA-Z0-9_-][a-zA-Z0-9_.-]*$")
    return pattern.search(repo)!=null

static func version_parts(value: String) -> Array:
    var parts := value.to_lower().trim_prefix("v").split(".")
    if parts.size()<2 or parts.size()>3:
        return []
    var values := []
    for part in parts:
        if part.length()>9 or not part.is_valid_int() or part.begins_with("-") or part.begins_with("+"):
            return []
        values.append(int(part))
    if values.size()==2:
        values.append(0)
    return values

func check_now():
    if busy or not configured():
        return
    tag = ""
    notes = ""
    busy = true
    status = "正在检查 GitHub 上的正式版本…"
    refreshed.emit()
    var url := "https://api.github.com/repos/"+repo+"/releases/latest"
    var headers := PackedStringArray(["Accept: application/vnd.github+json","User-Agent: MyLab/"+current])
    if request(url,headers)!=OK:
        finish("无法发起检查，请稍后重试。")

func finish(message: String):
    busy = false
    status = message
    refreshed.emit()

func receive(result: int,code: int,_headers: PackedStringArray,body: PackedByteArray):
    if result!=RESULT_SUCCESS:
        finish("连接 GitHub 超时，请稍后重试。" if result==RESULT_TIMEOUT else "无法连接 GitHub，请检查网络后重试。")
        return
    if code!=200:
        if code==404:
            finish("没有找到公开的正式版本，请稍后重试。")
        elif code in [403,429]:
            finish("GitHub 暂时限制了访问，请稍后重试。")
        else:
            finish("检查失败（HTTP %d），请稍后重试。"%code)
        return
    var data = JSON.parse_string(body.get_string_from_utf8())
    if not data is Dictionary or not data.get("tag_name") is String or data.get("draft",false) or data.get("prerelease",false):
        finish("未获取到有效的正式版本信息。")
        return
    var remote := version_parts(data.tag_name)
    var local := version_parts(current)
    if remote.is_empty() or local.is_empty():
        finish("无法识别版本号，请稍后重试。")
        return
    tag = ""
    notes = ""
    for i in 3:
        if remote[i]==local[i]:
            continue
        if remote[i]>local[i]:
            tag = data.tag_name
            if data.get("body") is String:
                notes = data.body.strip_edges().left(12000)
            finish("发现新版本 "+tag)
            return
        break
    finish("当前已是最新版本。")

func release_url() -> String:
    if not configured() or version_parts(tag).is_empty():
        return ""
    return "https://github.com/"+repo+"/releases/tag/"+tag

func visit():
    var url := release_url()
    if url!="" and OS.shell_open(url)!=OK:
        finish("无法打开浏览器，请访问 "+url)
