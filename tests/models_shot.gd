extends SceneTree
# Render de comparación: los 8 personajes en fila (cuerpo y busto).
const MA := preload("res://game/model_actor.gd")
var vps := []
func _init():
	var classes := ["espectro","hueso","aurora","jilguero","brisa","furia"]
	var hb := HBoxContainer.new()
	root.add_child(hb)
	for mode in ["full", "bust"]:
		pass
	var grid := GridContainer.new(); grid.columns = 6
	root.add_child(grid)
	for mode in ["full", "bust"]:
		for c in classes:
			var svc := SubViewportContainer.new(); svc.stretch = true
			svc.custom_minimum_size = Vector2(200, 300 if mode == "full" else 200)
			var vp := SubViewport.new(); vp.size = svc.custom_minimum_size
			svc.add_child(vp); grid.add_child(svc)
			MA.make_stage(vp, c, mode)
	await create_timer(1.5).timeout
	await process_frame
	root.get_texture().get_image().save_png("/tmp/models.png")
	quit()
