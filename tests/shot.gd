extends SceneTree
## 画面確認用：台を起動して 1G連 の1ゲームを自動で回し、スクリーンショットを保存する。
## xvfb-run godot --path . --rendering-driver opengl3 --resolution 720x1280 -s tests/shot.gd -- out.png

func _init() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://save.cfg"))
	var main: Control = load("res://main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.5).timeout
	var out: String = OS.get_cmdline_user_args()[0]
	# BIG 終了直後で 1G連 が当たっている状態を作る
	main.game.chain = 1
	main.game.chain_payout = 240
	main.game.zone_left = SlotData.ZONE_GAMES
	main.game.renchan_pending = true
	main._lever()
	await create_timer(0.15).timeout
	root.get_viewport().get_texture().get_image().save_png(out.replace(".png", "_1g.png"))
	await create_timer(0.6).timeout
	for i in 3:
		main._stop(i)
		await create_timer(0.35).timeout
	await create_timer(0.3).timeout
	root.get_viewport().get_texture().get_image().save_png(out)
	quit()
