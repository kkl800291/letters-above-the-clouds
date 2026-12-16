extends RefCounted
## Top-level builder for Emerald Forest (Island 02), connected east of Windbell Meadow.

const Route := preload("res://scripts/scenery/emerald_forest/route.gd")
const Bridge := preload("res://scripts/scenery/emerald_forest/bridge.gd")
const Terrain := preload("res://scripts/scenery/emerald_forest/terrain.gd")
const Stream := preload("res://scripts/scenery/emerald_forest/stream.gd")
const Flora := preload("res://scripts/scenery/emerald_forest/flora.gd")
const Treehouse := preload("res://scripts/scenery/emerald_forest/treehouse.gd")
const ViewObstacle := preload("res://scripts/scenery/view_obstacle.gd")

var treehouse_spot: InteractableSpot

func build(land: Node3D, water_shader: Shader) -> Array[ViewObstacle]:
	var island := Node3D.new()
	island.name = "EmeraldForestIsland"
	island.position = Vector3(Route.CENTER.x, Route.BASE, Route.CENTER.y)
	land.add_child(island)

	# Dedicated material instances per seasonal role so Seasons classifies every surface accurately.
	var turf_mat: ShaderMaterial = land._paint(0.0, 0.84)
	var stone_mat: ShaderMaterial = land._paint(0.0, 1.0)
	var timber_mat: ShaderMaterial = land._paint(0.0, 1.0)
	timber_mat.set_shader_parameter("reveal_player", true)
	var canopy_mat: ShaderMaterial = land._paint(0.76, 0.44)
	canopy_mat.set_shader_parameter("reveal_player", true)
	var flora_mat: ShaderMaterial = land._paint(0.36, 0.78)
	flora_mat.set_shader_parameter("reveal_player", true)
	var shade_mat: ShaderMaterial = land._paint(0.0, 1.0)

	Bridge.build_cloud_bridge(land, stone_mat)
	Terrain.new().build(island, turf_mat, stone_mat)
	Stream.new().build(island, water_shader, stone_mat)
	Bridge.build_brook_bridge(island, stone_mat)

	var obstacles: Array[ViewObstacle] = []
	obstacles.append_array(Flora.new().build(island, timber_mat, canopy_mat, flora_mat, shade_mat))
	var th := Treehouse.new()
	obstacles.append_array(th.build(island, timber_mat, canopy_mat, stone_mat))
	treehouse_spot = th.treehouse_spot
	return obstacles
