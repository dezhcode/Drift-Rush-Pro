extends SceneTree
# Native and compatibility paths, not a physical handset benchmark.
func _initialize():
    call_deferred("go")
func go():
    var game=load("res://rush.tscn").instantiate()
    root.add_child(game)
    game.can_save=false
    game.muted=false
    game.set_physics_process(false)
    game._load_stage(0)
    var legacy=OS.get_environment("DRIFT_AUDIO_FORCE_LEGACY")=="1"
    if legacy:
        if game.native_playback or not game.sounds.has("motor"):
            print("FALLBACK FAIL")
            quit(1)
            return
    elif not game.native_playback or game.native_failed or game.sounds.has("motor"):
        print("NATIVE FAIL")
        quit(1)
        return
    game._button(true,Vector2(150,870),1)
    game._button(false,Vector2.ZERO,1)
    for t in 140:
        game._physics_process(1./60.)
        if t%12==0:await process_frame
    var ok=(game.sounds.motor.volume_linear>0. if legacy else game.native_frames>0 and not game.native_failed)
    print("AUDIO SMOKE ", "LEGACY " if legacy else "NATIVE ", "PASS" if ok else "FAIL")
    for a in game.sounds.values():a.stop()
    game.queue_free()
    await process_frame
    quit(0 if ok else 1)
