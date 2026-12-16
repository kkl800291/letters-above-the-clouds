extends RefCounted
class_name WorldPreloader

## Multi-threaded background GLB & sky preloader using Godot 4's ResourceLoader threads.
## Decodes heavy outdoor models on worker threads while the player is in the Title Room
## or watching the Sky-inspired cloud veil, eliminating 200-650ms main-thread disk/parse freezes.

const HOME_ASSETS: Array[String] = [
	"res://assets/sky/summer_clouds.png",
	"res://assets/models/buildings/post_office.glb",
	"res://assets/models/buildings/cottage_west.glb",
	"res://assets/models/buildings/cottage_east.glb",
	"res://assets/models/props/red_postbox.glb",
	"res://assets/models/props/mail_dispatch_board.glb",
	"res://assets/models/vehicles/airship_envelope.glb",
	"res://assets/models/vehicles/airship_gondola.glb",
	"res://assets/models/buildings/windmill_tower.glb",
	"res://assets/models/props/windmill_wagon.glb",
	"res://assets/models/props/fluffy_sheep.glb",
	"res://assets/models/props/golden_haystack.glb",
	"res://assets/models/props/scenic_bench.glb",
	"res://assets/models/buildings/ranger_treehouse.glb",
	"res://assets/models/props/forest_porch_table.glb",
	"res://assets/models/props/stamp_signpost.glb",
	"res://assets/models/nature/mossy_boulder_cluster.glb",
	"res://assets/models/residents/granny.glb",
	"res://assets/models/residents/wright.glb",
	"res://assets/models/residents/keeper.glb",
	"res://assets/models/animals/sika_deer_doe.glb",
	"res://assets/models/animals/sika_deer_stag.glb",
	"res://assets/models/animals/sika_deer_fawn.glb",
	"res://assets/models/animals/seagull.glb",
	"res://assets/models/animals/sparrow.glb",
	"res://assets/models/animals/jetty_crab.glb",
	"res://assets/models/animals/river_trout.glb",
	"res://assets/models/animals/ginger_cat.glb",
	"res://assets/models/animals/carrier_pigeon.glb",
	"res://assets/models/animals/meadow_rabbit.glb",
	"res://assets/models/props/mooring_bollard_set.glb",
	"res://assets/models/props/harbor_lantern_post.glb",
	"res://assets/models/props/pier_supply_rack.glb",
]

const OUTER_ASSETS: Array[String] = [
	"res://assets/models/buildings/lighthouse.glb",
	"res://assets/models/buildings/keeper_cottage.glb",
	"res://assets/models/buildings/terrace_barn.glb",
	"res://assets/models/props/waterwheel.glb",
	"res://assets/models/buildings/bathhouse.glb",
	"res://assets/models/props/hotspring_tub_set.glb",
	"res://assets/models/props/stone_lantern.glb",
	"res://assets/models/nature/bamboo_grove.glb",
	"res://assets/models/buildings/observatory_ruins.glb",
	"res://assets/models/props/starlight_crystal.glb",
	"res://assets/models/props/coastal_flagpost.glb",
	"res://assets/models/props/jetty_beacon.glb",
	"res://assets/models/props/harbor_cargo_cluster.glb",
	"res://assets/models/props/onsen_torii_gate.glb",
	"res://assets/models/props/starlight_brazier.glb",
	"res://assets/models/residents/lighthouse_keeper.glb",
	"res://assets/models/residents/terrace_farmer.glb",
	"res://assets/models/residents/astronomer.glb",
	"res://assets/models/residents/innkeeper.glb",
	"res://assets/models/animals/onsen_monkey.glb",
	"res://assets/textures/docks/dock_lighthouse.png",
	"res://assets/textures/docks/dock_terraces.png",
	"res://assets/textures/docks/dock_hotspring.png",
	"res://assets/textures/docks/dock_observatory.png",
]

static var _requested: Dictionary = {} # path -> true
static var _cache: Dictionary = {} # path -> Resource (keeps ResourceCache warm until build consumes it)

static func start_home_preload() -> void:
	_request_batch(HOME_ASSETS)

static func start_outer_preload() -> void:
	_request_batch(OUTER_ASSETS)

static func _request_batch(paths: Array[String]) -> void:
	for path in paths:
		if _cache.has(path) or _requested.has(path):
			continue
		if not ResourceLoader.exists(path):
			_requested[path] = true
			continue
		var err := ResourceLoader.load_threaded_request(path, "", true)
		if err == OK:
			_requested[path] = true

## Polls up to `max_collect` completed resources per frame without blocking the main thread.
## Returns completion ratio in [0.0, 1.0].
static func poll_home(max_collect: int = 4) -> float:
	return _poll_batch(HOME_ASSETS, max_collect)

static func poll_outer(max_collect: int = 2) -> float:
	return _poll_batch(OUTER_ASSETS, max_collect)

static func _poll_batch(paths: Array[String], max_collect: int) -> float:
	if paths.is_empty():
		return 1.0
	var done := 0
	var collected := 0
	for path in paths:
		if _cache.has(path) or not ResourceLoader.exists(path):
			done += 1
			continue
		if not _requested.has(path):
			var err := ResourceLoader.load_threaded_request(path, "", true)
			if err == OK:
				_requested[path] = true
			else:
				done += 1
			continue
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			if collected < max_collect:
				var res := ResourceLoader.load_threaded_get(path)
				if res:
					_cache[path] = res
				collected += 1
				done += 1
		elif status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			done += 1
	return float(done) / float(paths.size())

static func release_home_cache() -> void:
	for path in HOME_ASSETS:
		_cache.erase(path)
		_requested.erase(path)

static func release_cache() -> void:
	_cache.clear()
	_requested.clear()
