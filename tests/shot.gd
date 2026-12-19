extends SceneTree
## 画面確認用：台を起動して自動で1ゲーム回し、スクリーンショットを保存する。
## xvfb-run godot --path . --rendering-driver opengl3 -s tests/shot.gd -- out.png

func _init() -> void:
	var main: Control = load("res://main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.5).timeout
	main.credit = 500
	main.bonus_held = SlotData.Role.BIG
	main._lever()
	await create_timer(0.6).timeout
	var mid_path := OS.get_cmdline_user_args()[0].replace(".png", "_spin.png")
	root.get_viewport().get_texture().get_image().save_png(mid_path)
	for i in 3:
		main._stop(i)
		await create_timer(0.35).timeout
	await create_timer(0.6).timeout
	root.get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	quit()
