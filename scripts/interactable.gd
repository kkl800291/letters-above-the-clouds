extends Node3D
class_name InteractableSpot

const PostalCopy := preload("res://scripts/story/postal_copy.gd")
const ENVELOPE := """<svg xmlns="http://www.w3.org/2000/svg" width="160" height="152" viewBox="0 0 160 152">
<defs><radialGradient id="glow"><stop stop-color="#ffe7a3" stop-opacity=".8"/><stop offset="1" stop-color="#ffda76" stop-opacity="0"/></radialGradient></defs>
<ellipse cx="80" cy="67" rx="80" ry="65" fill="url(#glow)"/>
<g transform="rotate(-10 80 67)" stroke-linejoin="round">
<rect x="28" y="38" width="104" height="64" rx="5" fill="#583822" opacity=".36"/>
<rect x="28" y="34" width="104" height="64" rx="5" fill="#ffedbf" stroke="#94612e" stroke-width="3"/>
<path d="M30 95 L77 57 Q80 55 83 57 L130 95" fill="#fff8dc" stroke="#bf863e" stroke-width="3"/>
<path d="M30 37 L77 70 Q80 72 83 70 L130 37" fill="#fffdf0" stroke="#9f642d" stroke-width="3"/>
<circle cx="80" cy="69" r="10" fill="#b34831"/><circle cx="80" cy="68" r="7" fill="#d75b3a"/>
<path d="M75 66 Q78 61 82 63" fill="none" stroke="#ffcf92" stroke-width="2"/>
</g>
<path fill="#fff7c9" d="M131 6 L134 19 L147 22 L134 25 L131 38 L128 25 L115 22 L128 19Z M23 31 L25 39 L33 41 L25 43 L23 51 L21 43 L13 41 L21 39Z"/>
<path fill="#fff9d6" stroke="#e7b555" stroke-width="1.6" d="M80 119 L89 128 L80 137 L71 128Z"/>
</svg>"""

@export var prompt_label: String = ""
@export var letter_title: String = ""
@export_multiline var letter_body: String = ""
@export var interact_radius: float = 2.6
var group_name: StringName = &"interactables"
var story_id: String
var letter_signature: String

static var _envelope_texture: ImageTexture
var _beacon := Sprite3D.new()
var _anchor := Vector3.UP * 2.0
var _time := 0.0

func bind_letter(id: String, anchor: Vector3) -> void:
	story_id = id
	_anchor = anchor
	var copy: Dictionary = PostalCopy.LETTERS[id]
	prompt_label = copy.prompt
	letter_title = copy.title
	letter_body = copy.body
	letter_signature = copy.signature

func _ready() -> void:
	add_to_group(group_name)
	if not _envelope_texture:
		var image := Image.new()
		image.load_svg_from_string(ENVELOPE)
		image.generate_mipmaps()
		_envelope_texture = ImageTexture.create_from_image(image)
	_beacon.name = "Envelope"
	_beacon.texture = _envelope_texture
	_beacon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beacon.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_beacon.position = _anchor
	_beacon.hide()
	add_child(_beacon)

func _process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group("postman") as PlayerPostman
	var camera := get_viewport().get_camera_3d()
	if not player or player.controls_locked or not camera:
		_beacon.hide()
		return
	var distance := player.global_position.distance_to(global_position)
	var alpha := 1.0 - smoothstep(interact_radius, interact_radius + 1.15, distance)
	if alpha <= 0.0:
		_beacon.hide()
		return
	_time += delta
	_beacon.position = _anchor + Vector3.UP * (sin(_time * 2.25) * 0.045)
	# Keep the seal legible in both camera modes, with ordinary 3D depth testing.
	var depth := -camera.to_local(_beacon.global_position).z
	_beacon.pixel_size = clampf(depth * tan(deg_to_rad(camera.fov * 0.5)) * 0.00095, 0.0018, 0.009)
	_beacon.modulate.a = alpha
	_beacon.visible = depth > camera.near
