extends RefCounted
# Audio: sounds assets/audio/ se naam se load hoti hain (.ogg / .mp3 / .wav).
# File na ho to bas awaaz nahi aayegi, game crash nahi hoga.

const DIR := "res://assets/audio/"
const EXTS := ["ogg", "mp3", "wav"]

static var _cache: Dictionary = {}


static func get_stream(sound: String) -> AudioStream:
	if sound == "":
		return null
	if _cache.has(sound):
		return _cache[sound]
	var st: AudioStream = null
	for e in EXTS:
		var p: String = DIR + sound + "." + String(e)
		if ResourceLoader.exists(p):
			st = load(p)
			break
	_cache[sound] = st
	return st


# Apni awaaz (fire, reload, hurt...) - seedha kaan me
static func play2d(root: Node, sound: String, vol_db: float = 0.0) -> void:
	var st := get_stream(sound)
	if st == null or root == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = st
	p.volume_db = vol_db
	root.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


# Door ki awaaz (dushman ki goli, blast): doori ke hisaab se halki hoti hai
static func play3d(root: Node, sound: String, pos: Vector3, vol_db: float = 0.0, fallback: String = "", max_dist: float = 70.0) -> void:
	var st := get_stream(sound)
	if st == null:
		st = get_stream(fallback)
	if st == null or root == null:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = st
	p.volume_db = vol_db
	p.max_distance = max_dist
	p.unit_size = 8.0
	root.add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.play()


# Background music, loop me chalta rehta hai
static func music(root: Node, sound: String, vol_db: float = -8.0) -> void:
	var st := get_stream(sound)
	if st == null or root == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = st
	p.volume_db = vol_db
	p.add_to_group("music")
	root.add_child(p)
	p.finished.connect(p.play)
	p.play()


static func stop_music(tree: SceneTree) -> void:
	for m in tree.get_nodes_in_group("music"):
		if is_instance_valid(m):
			var tw := (m as Node).create_tween()
			tw.tween_property(m, "volume_db", -60.0, 1.5)
			tw.tween_callback((m as Node).queue_free)
