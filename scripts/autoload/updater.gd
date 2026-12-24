extends Node
## Checks GitHub Releases for a newer build and launches the APK download on Android.

signal update_available(tag: String, url: String)

const REPO := "hyperjank/halls-of-power"
var latest_tag: String = ""
var download_url: String = ""
var available: bool = false
var _http: HTTPRequest = null
var _asset: String = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("check")


func current_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "0.0.0"))


func _asset_for_device() -> String:
	var m: String = OS.get_model_name().to_upper()
	if m.contains("477") or m.contains("ANBERNIC") or m.contains("RG4"):
		return "HALLS_OF_POWER_rg477m.apk"
	return "HALLS_OF_POWER_rp6.apk"


func _ver_tuple(v: String) -> Array:
	var s: String = v.strip_edges().trim_prefix("v").trim_prefix("V")
	var parts: PackedStringArray = s.split(".")
	var out: Array = []
	for p in parts:
		var n: int = int(p) if p.is_valid_int() else 0
		out.append(n)
	while out.size() < 3:
		out.append(0)
	return out


func _is_newer(candidate: String, current: String) -> bool:
	var a: Array = _ver_tuple(candidate)
	var b: Array = _ver_tuple(current)
	for i in range(3):
		if int(a[i]) > int(b[i]):
			return true
		if int(a[i]) < int(b[i]):
			return false
	return false


func check() -> void:
	if _http != null:
		return
	if OS.get_environment("HOP_NO_UPDATE") == "1":
		return
	_http = HTTPRequest.new()
	_http.timeout = 12.0
	add_child(_http)
	_http.request_completed.connect(_on_response)
	var err: int = _http.request("https://api.github.com/repos/%s/releases/latest" % REPO,
		["User-Agent: HALLS-OF-POWER-Updater", "Accept: application/vnd.github+json"], HTTPClient.METHOD_GET)
	if err != OK:
		_http.queue_free()
		_http = null


func _on_response(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if _http != null:
		_http.queue_free()
		_http = null
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		return
	var parsed = JSON.parse_string(body.get_string_from_utf8())
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var tag: String = str(parsed.get("tag_name", ""))
	if tag == "" or not _is_newer(tag, current_version()):
		return
	latest_tag = tag
	_asset = _asset_for_device() if OS.get_name() == "Android" else "HOP_Launcher.sh"
	if OS.get_name() == "Android":
		download_url = "https://github.com/%s/releases/latest/download/%s" % [REPO, _asset]
	else:
		download_url = "https://github.com/%s/releases/latest" % REPO
	available = true
	update_available.emit(tag, download_url)
	if OS.get_name() == "Android":
		_auto_open_once()


func open_update() -> void:
	if download_url == "":
		return
	OS.shell_open(download_url)


func _auto_open_once() -> void:
	# Android cannot install silently; opening the direct APK link starts the download
	# and the system installer prompts for confirmation. Only auto-open once per version.
	var cfg := ConfigFile.new()
	cfg.load("user://updater.cfg")
	if str(cfg.get_value("update", "auto_opened", "")) == latest_tag:
		return
	cfg.set_value("update", "auto_opened", latest_tag)
	cfg.save("user://updater.cfg")
	OS.shell_open(download_url)
