extends SceneTree
# Reproducible game-rendered Stage 11 capture; no save or leaderboard writes.
var g
var output=OS.get_environment("BRIDGE_CAPTURE")
func _initialize():
    call_deferred("go")
func shot(file:String):
    g.queue_redraw()
    await process_frame
    await RenderingServer.frame_post_draw
    var image=root.get_texture().get_image()
    if image.is_empty():return false
    var result=image.save_png(output.path_join(file))
    print("Captured ",file," score ",g.score," / ",g.points," at ",g.car)
    return result==OK
func go():
    g=load("res://rush.tscn").instantiate()
    root.add_child(g)
    g.can_save=false
    g.muted=true
    g.set_physics_process(false)
    await process_frame
    g.quality=1
    g._load_stage(10)
    var bridge=g.crossings[0]
    for b in g.crossings:
        if b.deck>=0:bridge=b;break
    g._button(true,Vector2(150,870),1)
    g._button(false,Vector2.ZERO,1)
    var delay=0
    var below=false
    var above=false
    for j in range(16000):
        if g.phase!=g.Mode.RUN:break
        if not g.held and g.score<g.turns.size() and g._remaining()<=190:g._button(true,Vector2(156,634),1)
        if g.hooked and g.cue:
            delay+=1
            if delay>=13:
                delay=0
                g._button(false,Vector2.ZERO,1)
        for k in 2:
            if g.phase==g.Mode.RUN:g._drive(1./120.)
        g.timer+=1./60.
        g._camera(1./60.)
        var distance=g.car.distance_to(bridge.centre)
        if distance<90 and g._is_below(bridge) and not below:
            below=await shot("Bridge-Underpass.png")
        if distance<125 and not g._is_below(bridge) and not above:
            above=await shot("Bridge-Stage11.png")
        if below and above:break
        if j%240==0:await process_frame
    print("BRIDGE VISUAL ","PASS" if above and below else "FAIL")
    quit(0 if above and below else 1)
