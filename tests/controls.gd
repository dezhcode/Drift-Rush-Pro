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
    var mid=g.shape.y*.5
    g._load_stage(0)
    tick(30)
    await capture("start")
    click(70,72)
    await capture("cup")
    for item in [g.lobby.box(g,"tab",1),g.lobby.box(g,"practice")]:
        var pos=g.lobby.frame(g)*item.get_center()
        click(pos.x,pos.y)
    await capture("test")
    var p=g._tile_rect(23).get_center()
    click(p.x,p.y)
    check(g.stage==23 and g.practice,"practice")
    var medals=g.medals.duplicate()
    var best=g.best.duplicate()
    var progress=g.unlocked
    for i in [23,0]:
        g._load_stage(i)
        click(444,777)
        click(70,72)
        check(g.phase==g.Mode.PAUSE,"pause")
        click(480,mid+90)
        check(g.phase==g.Mode.RUN,"resume")
        var delay=0
        var done=false
        for j in 1800:
            if g.phase!=g.Mode.RUN or g.score>=3:break
            if not g.held and g._remaining()<=190:touch(true)
            if g.hooked and not done and g.score==1 and -g.car.y>=g.apex:
                await capture("drift%d"%i)
                done=true
            if g.hooked and g.cue:
                delay+=1
                if delay>=13:
                    delay=0
                    touch(false)
            tick()
        check(g.score==3 and g.burst>0,"nitro "+str(i))
        tick(10)
        await capture("boost%d"%i)
    g._award()
    check(g.medals==medals and g.best==best and g.unlocked==progress,"practice saves")
    print("CONTROLS ", "FAIL" if failed else "PASS")
    g.queue_free()
    await process_frame
    await create_timer(.35).timeout
    quit(1 if failed else 0)
