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
    var cache=[]
    for i in 8:cache.append(load("res://art/valley%d.png"%i))
    var total=0
    var prev=0.
    for idx in 24:
        g.quality=idx%3
        g.high_rate=idx%6==5
        g._load_stage(idx)
        touch(true)
        var delay=0
        var peak=0.
        var top=0.
        var maxerror=0.
        var maxedge=0.
        var roll=0.
        var nitro=0.
        var t=0
        for j in 14000:
            if g.phase!=g.Mode.RUN:break
            if not g.held and g.score<g.turns.size() and g._remaining()<=190:touch(true)
            if g.hooked and g.cue:
                delay+=1
                if delay>=(13 if idx<12 else 10):
                    delay=0
                    maxerror=maxf(maxerror,absf(g.error))
                    touch(false)
            if OS.get_environment("TRACK_ONLY")=="1":
                for part in 2:
                    if g.phase==g.Mode.RUN:g._drive(1./120)
                if j%5==0:g._camera(5./60.)
            elif g.high_rate:
                for part in 2:g._physics_process(1./120)
            else:tick()
            t+=1
            top=maxf(top,g.sim.speed*3.6)
            peak=maxf(peak,absf(rad_to_deg(g.sim.drift)))
            roll=maxf(roll,absf(rad_to_deg(g.bank)))
            nitro=maxf(nitro,g.nitro)
            maxedge=maxf(maxedge,g.near_edge)
        print("%02d %d/%d perfect %d pts %d peak %.1f speed %.1f edge %.1f error %.3f roll %.1f boost %.1f sec %.1f "%[idx+1,g.score,g.turns.size(),g.perfect,g.points,peak,top,maxedge,maxerror,roll,nitro,t/60.],g.crash_reason)
        check(g.phase==g.Mode.WIN and g.stars==3 and g.score==g.turns.size(),"Stage "+str(idx+1))
        check(g.sim.limit>prev and (idx<12 or g.sim.assist==0.),"grip curve")
        prev=g.sim.limit
        total+=g.score
        await process_frame
    print("TOTAL ",total," REPORT ","FAILED" if failed else "PASS")
    for a in g.sounds.values():a.stop()
    g.queue_free()
    await process_frame
    await create_timer(.3).timeout
    quit(1 if failed else 0)
