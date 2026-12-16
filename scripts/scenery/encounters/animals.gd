extends "res://scripts/scenery/paint_batch.gd"
## Shared meshes, in metres. Birds fly toward local +Z, fish toward local +X.
const INK := Color("283044")
const CREAM := Color("fff0cf")
const RUSSET := Color("a35936")
const TEAL := Color("217881")

func _oval(p: Vector3, r: Vector3, col: Color, sides := 8) -> void:
	for j in 4:
		var lat := PI * (float(j) / 4.0 - 0.5)
		var next := lat + PI / 4.0
		var tint := col.darkened(0.24 - j * 0.075)
		for i in sides:
			var a := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / sides)
			var b := a.rotated(Vector3.UP, TAU / sides)
			var shade := tint.lightened(0.08 * (1.0 + a.x))
			quad(p+r*(a*cos(lat)+Vector3.UP*sin(lat)), p+r*(b*cos(lat)+Vector3.UP*sin(lat)),
				p+r*(b*cos(next)+Vector3.UP*sin(next)), p+r*(a*cos(next)+Vector3.UP*sin(next)), shade)

func sparrow() -> Mesh:
	_oval(Vector3.ZERO,Vector3(0.118,0.12,0.175),Color("ce8648"))
	_oval(Vector3(0,-0.029,0.064),Vector3(0.106,0.096,0.126),CREAM)
	_oval(Vector3(0,0.093,0.113),Vector3(0.112,0.101,0.111),RUSSET)
	for side: float in [-1,1]:
		_oval(Vector3(0.075*side,0.072,0.154),Vector3(0.037,0.047,0.054),CREAM,6)
		_oval(Vector3(0.084*side,0.106,0.176),Vector3.ONE*0.021,INK,6)
		_oval(Vector3(0.093*side,0.115,0.187),Vector3.ONE*0.007,Color.WHITE,4)
		pole(Vector3(0.046*side,-0.083,0),Vector3(0.05*side,-0.15,0.04),0.011,0.008,RUSSET,4)
		leaf(Vector3(0,0,-0.11),Vector3(0.05*side,0.065,-0.30),Vector3.RIGHT*0.052,Color("664544"))
	pole(Vector3(0,0.082,0.199),Vector3(0,0.069,0.283),0.04,0.002,Color("f6b039"),5)
	return surface.commit()

func feather() -> Mesh:
	# Shoulder is the origin. Overlapping primaries fold back when perched.
	quad(Vector3(0,0,0.08),Vector3(0.18,0.028,0.065),Vector3(0.21,0,-0.112),Vector3(0,0,-0.11),Color("795344"))
	for i in 4:
		var tip := Vector3(0.31-i*0.023,-0.01,-0.045-i*0.055)
		leaf(Vector3(0.085,0.01,0.055-i*0.037),tip,Vector3.BACK*0.034,Color("503943").lightened(i*0.045))
	box(Vector3(0.133,0.028,-0.019),Vector3(0.026,0.01,0.154),CREAM)
	return surface.commit()

func butterfly() -> Mesh:
	# A dark scalloped border, pale eyespots and a second, smaller hindwing.
	for j in 2:
		var end := Vector3(0.196-j*0.049,0.0,0.125-j*0.241)
		var width := Vector3(-end.z,0,end.x).normalized()*(0.087-j*0.021)
		leaf(Vector3.ZERO,end,width,INK)
		var tint := Color("ffba35") if j==0 else Color("ff8230")
		for h: float in [-0.004,0.004]:
			var lift := Vector3.UP*h
			leaf(lift,end*0.83+lift,width*0.77,tint)
			_oval(end*0.87+lift+width*0.19,Vector3(0.016,0.003,0.014),CREAM,5)
	pole(Vector3(0,0,-0.07),Vector3(0,0,0.079),0.009,0.012,INK,5)
	pole(Vector3(0,0,0.04),Vector3(0.04,0.014,0.12),0.005,0.002,INK,4)
	return surface.commit()

func trout() -> Mesh:
	_oval(Vector3.ZERO,Vector3(0.225,0.086,0.069),TEAL,10)
	_oval(Vector3(0.017,-0.029,0),Vector3(0.199,0.057,0.072),Color("ffce70"))
	for side: float in [-1,1]:
		_oval(Vector3(0.133,0.023,0.055*side),Vector3.ONE*0.025,CREAM,6)
		_oval(Vector3(0.137,0.024,0.067*side),Vector3.ONE*0.016,INK,5)
		leaf(Vector3(0.07,0,0.048*side),Vector3(-0.042,-0.058,0.126*side),Vector3.UP*0.034,Color("f08044"))
		for i in 3:
			_oval(Vector3(-0.093+i*0.06,0.015,0.067*side),Vector3.ONE*0.013,CREAM,4)
		triangle(Vector3(-0.16,0,0),Vector3(-0.314,0.128*side,0),Vector3(-0.278,0,0),Color("f5844c"))
	triangle(Vector3(-0.11,0.064,0),Vector3(-0.064,0.154,0),Vector3(0.06,0.078,0),TEAL)
	return surface.commit()

func ripple() -> Mesh:
	for i in 36:
		if i%12==0:
			continue
		var a := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/36)
		var b := a.rotated(Vector3.UP,TAU/36)
		quad(a*0.93,a,b,b*0.93,Color("e7ffff"))
	return surface.commit()

func drop() -> Mesh:
	_oval(Vector3.ZERO,Vector3(0.029,0.06,0.029),Color("baffff"),5)
	return surface.commit()

func crab() -> Mesh:
	var red := Color("e85334")
	_oval(Vector3.ZERO,Vector3(0.169,0.089,0.122),red)
	_oval(Vector3(0,-0.032,0.045),Vector3(0.138,0.061,0.087),Color("ffc272"))
	for side: float in [-1,1]:
		for i in 3:
			var joint := Vector3(side*0.186,0,-0.10+i*0.07)
			pole(joint*0.6,joint,0.023,0.017,red,5)
			pole(joint,joint+Vector3(0.047*side,-0.108,0),0.019,0.006,RUSSET,5)
		var claw := Vector3(0.195*side,0.055,0.105)
		pole(Vector3(0,0,0.045),claw,0.028,0.031,red,5)
		_oval(claw,Vector3(0.061,0.052,0.049),red,6)
		for n in [-1,1]:
			pole(claw,claw+Vector3(0.028*n,0.074,0.074),0.032,0.006,Color("ff9457"),5)
		var eye := Vector3(0.065*side,0.098,0.083)
		_oval(eye,Vector3.ONE*0.039,CREAM,6)
		_oval(eye+Vector3(0,0.006,0.026),Vector3.ONE*0.023,INK,6)
	return surface.commit()

func dragonfly() -> Mesh:
	var shell := Color("36ae89")
	pole(Vector3(0, 0, -0.226), Vector3(0, 0, 0.038), 0.008, 0.021, shell, 5)
	for i in 3:
		var z := -0.070 - 0.049 * i
		pole(Vector3(0, 0, z), Vector3(0, 0, z - 0.011), 0.019 - 0.003 * i, 0.017 - 0.003 * i, TEAL, 5)
	_oval(Vector3(0, 0, 0.051), Vector3(0.031, 0.025, 0.043), shell, 6)
	for side: float in [-1, 1]:
		_oval(Vector3(0.021 * side, 0.013, 0.083), Vector3.ONE * 0.018, Color("174d57"), 5)
	return surface.commit()

func dragonfly_wing() -> Mesh:
	for i in 2:
		var root := Vector3(0, 0, 0.037 - i * 0.077)
		var tip := Vector3(0.194 - i * 0.016, 0, 0.020 - i * 0.098)
		leaf(root, tip, Vector3.BACK * (0.028 + 0.011 * i), Color("aaf1bc"))
		leaf(root + Vector3.UP * 0.001, tip + Vector3.UP * 0.001, Vector3.BACK * 0.006, Color("d9ffdb"))
	return surface.commit()

func creek_fish() -> Mesh:
	_oval(Vector3.ZERO, Vector3(0.044, 0.032, 0.138), Color("8cdac1"), 7)
	for side: float in [-1, 1]:
		var x := 0.041 * side
		leaf(Vector3(x, 0.0, 0.082), Vector3(x * 0.46, -0.005, -0.113), Vector3.UP * 0.011, Color("d4ffe5"))
		_oval(Vector3(0.030 * side, 0.014, 0.096), Vector3.ONE * 0.010, Color("205766"), 5)
		triangle(Vector3(x, 0, 0.043), Vector3(x * 1.47, -0.028, -0.050), Vector3(x, -0.014, -0.030), Color("76ceb7"))
	return surface.commit()

func creek_fish_tail() -> Mesh:
	var joint := Vector3(0, 0, -0.029)
	var middle := Vector3(0, 0, -0.077)
	var tint := Color("79d5bd")
	triangle(Vector3.ZERO, joint + Vector3.UP * 0.023, middle, tint)
	triangle(Vector3.ZERO, middle, joint - Vector3.UP * 0.023, tint)
	triangle(joint, Vector3(0, 0.046, -0.111), middle, Color("b8f1d1"))
	triangle(joint, middle, Vector3(0, -0.042, -0.106), tint)
	leaf(Vector3.ZERO, middle, Vector3.RIGHT * 0.017, tint)
	triangle(joint, Vector3(0.026, 0.01, -0.111), middle, Color("b8f1d1"))
	triangle(joint, middle, Vector3(-0.022, -0.01, -0.106), tint)
	return surface.commit()

# The imported animal coats are single meshes. Bend their head, ears and tail
# in the existing toon pass so joint motion adds no extra geometry or draw calls.
static var _pose_shader: Shader
const TOON := preload("res://shaders/ghibli_toon.gdshader")
const POSE_VERTEX := """
uniform mat4 animal_from_mesh;
uniform mat4 mesh_from_animal;
uniform vec3 animal_min;
uniform vec3 animal_size;
uniform vec4 anatomy;
instance uniform vec4 animal_pose; // head pitch, head yaw, tail swish, ear lift
instance uniform vec2 animal_gait; // step phase, stride weight

vec2 rotate_pose(vec2 v, float a) {
	float s = sin(a);
	float c = cos(a);
	return vec2(c * v.x - s * v.y, s * v.x + c * v.y);
}

void vertex() {
	vec3 p = (animal_from_mesh * vec4(VERTEX, 1.0)).xyz;
	vec3 u = (p - animal_min) / animal_size;
	float head = smoothstep(anatomy.x - 0.10, anatomy.x + 0.14, u.z) * smoothstep(0.28, 0.55, u.y);
	float tail = (1.0 - smoothstep(anatomy.z - 0.13, anatomy.z, u.z)) * smoothstep(0.30, 0.56, u.y);
	float ear = smoothstep(anatomy.w - 0.055, anatomy.w + 0.065, u.y) * head;
	float leg = 1.0 - smoothstep(0.08, 0.36, u.y);
	float pair = smoothstep(-0.025, 0.025, (u.x - 0.5) * (u.z - 0.5));
	float stride = sin(animal_gait.x + pair * 3.14159) * leg * animal_gait.y;
	p.z += stride * animal_size.z * 0.067;
	p.y += max(0.0, stride) * animal_size.y * 0.058;
	vec3 hinge = animal_min + animal_size * vec3(0.5, anatomy.y, anatomy.x);
	vec3 n = mat3(animal_from_mesh) * NORMAL;
	vec3 v = p - hinge;
	v.yz = rotate_pose(v.yz, head * animal_pose.x);
	v.xz = rotate_pose(v.xz, head * animal_pose.y);
	n.yz = rotate_pose(n.yz, head * animal_pose.x);
	n.xz = rotate_pose(n.xz, head * animal_pose.y);
	p = hinge + v;
	p.x += tail * animal_pose.z * animal_size.x * 0.48;
	p.y += ear * animal_pose.w * animal_size.y * 0.16;
	p.x -= sign(u.x - 0.5) * ear * animal_pose.w * animal_size.x * 0.17;
	VERTEX = (mesh_from_animal * vec4(p, 1.0)).xyz;
	NORMAL = normalize(mat3(mesh_from_animal) * n);
"""

static func attach_pose(pivot: Node3D, model: Node3D, anatomy: Vector4) -> Array[MeshInstance3D]:
	var meshes: Array[MeshInstance3D] = []
	if not _pose_shader:
		if not TOON.code.contains("void vertex() {"):
			return meshes
		_pose_shader = Shader.new()
		_pose_shader.code = TOON.code.replace("void vertex() {", POSE_VERTEX)
	var pivot_inverse := pivot.global_transform.affine_inverse()
	var bounds := AABB()
	for child in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := child as MeshInstance3D
		if not mesh.mesh or mesh.get_blend_shape_count() > 0 or mesh.skin:
			continue
		var box := (pivot_inverse * mesh.global_transform) * mesh.get_aabb()
		bounds = box if meshes.is_empty() else bounds.merge(box)
		meshes.append(mesh)
	for mesh in meshes:
		var to_animal := pivot_inverse * mesh.global_transform
		for i in mesh.mesh.get_surface_count():
			var material := mesh.get_active_material(i) as ShaderMaterial
			if not material or material.shader != TOON:
				continue
			var pose_mat := ShaderMaterial.new()
			pose_mat.shader = _pose_shader
			for uniform: Dictionary in TOON.get_shader_uniform_list():
				var key: String = uniform["name"]
				var value: Variant = material.get_shader_parameter(key)
				if value != null:
					pose_mat.set_shader_parameter(key, value)
			pose_mat.set_shader_parameter("animal_from_mesh", to_animal)
			pose_mat.set_shader_parameter("mesh_from_animal", to_animal.affine_inverse())
			pose_mat.set_shader_parameter("animal_min", bounds.position)
			pose_mat.set_shader_parameter("animal_size", bounds.size.max(Vector3.ONE * 0.01))
			pose_mat.set_shader_parameter("anatomy", anatomy)
			mesh.set_surface_override_material(i, pose_mat)
		mesh.extra_cull_margin = 0.18
	return meshes

static func set_pose(meshes: Array[MeshInstance3D], body: Vector4, gait: Vector2) -> void:
	for mesh in meshes:
		mesh.set_instance_shader_parameter("animal_pose", body)
		mesh.set_instance_shader_parameter("animal_gait", gait)
