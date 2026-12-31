extends SceneTree
# Automated regression tests outside the game. Interactions use the same screen-touch handler.
var g
var output=OS.get_environment("CAPTURE_PATH")
var failed=false
var frame=0
var taps=[]
var capture_events=false
func _initialize():
    call_deferred("go")
func check(b,note):
    if not b:
        failed=true
        print("FAIL ",note)
func touch(on,xy=Vector2(144,1024)):
    var e=InputEventScreenTouch.new()
    e.index=0
    e.pressed=on
    e.position=g.to_global(xy)
    g._input(e)
    if capture_events:taps.append([frame,on])
func click(x,y):
    touch(true,Vector2(x,y))
    touch(false,Vector2(x,y))
func tick(n=1):
    for i in n:
        g._physics_process(1./60)
        frame+=1
func capture(tag):
    if output.is_empty():return
    g.queue_redraw()
    await process_frame
    await RenderingServer.frame_post_draw
    root.get_texture().get_image().save_png(output+"/"+tag+".png")
func new_game():
    g=load("res://rush.tscn").instantiate()
    root.add_child(g)
    g.can_save=false
    g.set_physics_process(false)
    g.muted=true
    await process_frame
func go():
    await new_game()
    g.high_rate=false
    g.quality=1
    g._load_stage(0)
    var m=g.shape.y*.5
    await capture("grid")
    click(830,72)
    check(g.options,"options")
    await capture("options")
    click(480,m-245)
    check(g.quality==0 and Engine.max_fps==30,"low")
    click(480,m+450)
    check(g.phase==g.Mode.READY and not g.options,"done")
    await capture("low")
    click(830,72)
    click(480,m+21)
    click(480,m+177)
    check(g.quality==2 and Engine.max_fps==120 and Engine.physics_ticks_per_second==120,"ultra fast")
    await capture("ultra")
    click(480,m+177)
    click(480,m+448)
    check(Engine.max_fps==60 and Engine.physics_ticks_per_second==60,"ultra standard")
    for i in [0,23,3]:
        g._load_stage(i)
        touch(true)
        var done=false
        var mid=false
        for j in 1500:
            if g.phase!=g.Mode.RUN or g.score==3:break
            if not g.held and g._remaining()<190:touch(true)
            if i==23 and -g.car.y>=1260 and not mid:
                mid=true
                await capture("cliff")
            if g.hooked and g.score==1 and g.error>-.71 and not done:
                done=true
                await capture("drift%d"%i)
            if g.hooked and g.error>=-absf(g.sim.yaw_speed)/120.:touch(false)
            tick()
        check(g.score==3,"turns")
        tick(12)
        await capture("boost%d"%i)
        if i==23:
            tick(23)
            await capture("tunnel")
    click(70,72)
    click(480,m-475)
    check(g.options and g.phase==g.Mode.PAUSE,"paused settings")
    click(480,m-112)
    click(480,m+448)
    click(480,m+89)
    check(g.quality==1 and g.phase==g.Mode.RUN,"high resume")
    print("GRAPHICS ", "FAIL" if failed else "PASS")
    g.queue_free()
    await process_frame
    await create_timer(.33).timeout
    quit(1 if failed else 0)
