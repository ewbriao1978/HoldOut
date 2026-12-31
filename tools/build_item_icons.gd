extends SceneTree
## Fotografa cada item e grava o ícone que aparece na bolsa.
## Precisa de janela. Uso: godot --path . --script res://tools/build_item_icons.gd
## Depois, importe de novo o projeto. Um item novo precisa antes de uma imagem
## qualquer com o nome dele: sem ela, os dados do item não carregam.

const FOLDER := "res://assets/textures/items/"
const SIZE := 128


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	# Coberta por outra, a janela sincronizada quase para.
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	DirAccess.make_dir_recursive_absolute(FOLDER)
	for file in DirAccess.get_files_at("res://scenes/items"):
		if file.ends_with(".tscn"):
			await _photograph(file.get_basename())
	quit()


func _photograph(id: String) -> void:
	var view := SubViewport.new()
	view.size = Vector2i(SIZE, SIZE)
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_8X
	root.add_child(view)
	var item: Node3D = (load("res://scenes/items/%s.tscn" % id) as PackedScene).instantiate()
	view.add_child(item)
	var bounds := AABB()
	for mesh: MeshInstance3D in item.find_children("*", "MeshInstance3D", true, false):
		var box := mesh.global_transform * mesh.get_aabb()
		bounds = box if bounds.size == Vector3.ZERO else bounds.merge(box)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.light_energy = 1.3
	view.add_child(sun)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.75, 0.8, 0.85)
	world.environment.ambient_light_energy = 0.7
	view.add_child(world)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = bounds.size.length() * 1.02
	camera.near = 0.01
	view.add_child(camera)
	# Objetos chatos são vistos mais de cima.
	var flat := bounds.size.y < maxf(bounds.size.x, bounds.size.z) * 0.5
	var from := Vector3(0.35, 1.3 if flat else 0.35, 1.0).normalized()
	camera.look_at_from_position(bounds.get_center() + from, bounds.get_center())
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png(FOLDER + id + ".png")
	print(id)
	view.free()
