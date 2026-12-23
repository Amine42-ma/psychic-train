extends RefCounted
## Removes the white nets; invisible walls keep the ball inside the goal.

static func apply(root: Node, body: StaticBody3D) -> void:
	var mi := root.find_child("Arena", true, false) as MeshInstance3D
	var out := ArrayMesh.new()
	for i in mi.mesh.get_surface_count():
		var m := mi.mesh.surface_get_material(i)
		if m and m.resource_name == "net":
			continue
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mi.mesh.surface_get_arrays(i))
		out.surface_set_material(out.get_surface_count() - 1, m)
	mi.mesh = out
	var w: float = G.GOAL_HW
	var h: float = G.GOAL_H
	var r: float = G.HL - G.FLOOR_HL
	var faces := PackedVector3Array()
	for s in [-1.0, 1.0]:
		var z0: float = s * G.HL
		var z1: float = s * (G.HL + G.GOAL_D)
		for x in [-w, w]:
			_quad(faces, Vector3(x, 0, z0), Vector3(x, 0, z1), Vector3(x, h, z1), Vector3(x, h, z0))
			# below the floor curve, in front of the goal line
			for k in 8:
				var a := r * k / 8.0
				var b := r * (k + 1) / 8.0
				_quad(faces, Vector3(x, 0, s * (G.FLOOR_HL + a)), Vector3(x, 0, s * (G.FLOOR_HL + b)),
						Vector3(x, r - sqrt(r * r - b * b), s * (G.FLOOR_HL + b)), Vector3(x, r - sqrt(r * r - a * a), s * (G.FLOOR_HL + a)))
		_quad(faces, Vector3(-w, h, z0), Vector3(w, h, z0), Vector3(w, h, z1), Vector3(-w, h, z1))
	# back walls + a visible dark inside, so the sky doesn't show through the goals
	for s in [-1.0, 1.0]:
		var z0: float = s * G.HL
		var z1: float = s * (G.HL + G.GOAL_D)
		var box := PackedVector3Array()
		_quad(box, Vector3(-w, 0, z1), Vector3(w, 0, z1), Vector3(w, h, z1), Vector3(-w, h, z1))
		faces.append_array(box)
		for x in [-w, w]:
			_quad(box, Vector3(x, 0, z0), Vector3(x, 0, z1), Vector3(x, h, z1), Vector3(x, h, z0))
		_quad(box, Vector3(-w, h, z0), Vector3(w, h, z0), Vector3(w, h, z1), Vector3(-w, h, z1))
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = box
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.albedo_color = G.TEAM_COLORS[1 if s < 0.0 else 0].darkened(0.8)
		mesh.surface_set_material(0, mat)
		var vis := MeshInstance3D.new()
		vis.mesh = mesh
		vis.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(vis)
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)


static func _quad(o: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for p in [a, b, c, a, c, d]:
		o.append(p)
