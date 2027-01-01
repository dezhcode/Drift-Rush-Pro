extends SceneTree
# Run with a separate user data folder, as described in README.
func _initialize():
    call_deferred("go")
func go():
    if OS.get_environment("DRIFT_ISOLATED")!="1":
        quit(2)
        return
    var g=load("res://rush.tscn").instantiate()
    root.add_child(g)
    g.set_physics_process(false)
    g.medals.fill(0)
    g._load_stage(0)
    g.points=3000
    g.perfect=g.turns.size()
    g._award()
    g._load_stage(0)
    g.perfect=0
    g._award()
    g._load_stage(1)
    g.muted=true
    g.haptics=1
    g.quality=2
    g.high_rate=true
    g._persist()
    for node in g.sounds.values():node.stop()
    await process_frame
    g.queue_free()
    await process_frame
    var saved=load("res://rush.tscn").instantiate()
    root.add_child(saved)
    var ok=saved.best[0]==3000 and saved.medals[0]==3 and saved.unlocked==1 and saved.stage==1 and saved.muted and saved.haptics==1 and saved.quality==2 and saved.high_rate and Engine.max_fps==120
    print("SAVE AND RELOAD ", "PASS" if ok else "FAIL")
    saved.queue_free()
    await process_frame
    await create_timer(.45).timeout
    quit(0 if ok else 1)
