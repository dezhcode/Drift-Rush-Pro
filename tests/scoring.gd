extends SceneTree

func _initialize():
    call_deferred("run")

func run():
    var g=load("res://rush.tscn").instantiate()
    root.add_child(g)
    g.can_save=false
    g.set_physics_process(false)
    g._reset()
    var ok=true
    # Highest tier wins per drift. Normal drift resets the combo.
    for row in [[13,32,false,100],[30,56,false,500],[31,101,false,1050],[15,32,true,2000],[39,23,true,3750],[48,45,true,6000],[48,45,true,7000],[48,45,true,8000],[48,45,true,9000],[48,45,true,10000],[48,45,true,10000],[11,40,false,100]]:
        g.turn_peak=deg_to_rad(row[0])
        g.turn_edge=row[1]
        g._tally(row[2])
        print("delta ",g.reward," chain ",g.chain)
        ok=ok and g.reward==row[3]
    print("SCORING ", "PASS" if ok else "FAIL")
    for player in g.sounds.values():player.stop()
    g.queue_free()
    await process_frame
    await create_timer(.5).timeout
    quit(0 if ok else 1)
