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
    g.medals.fill(0)
    g.best.fill(0)
    g.unlocked=0
    g._load_stage(0)
    check(TranslationServer.get_locale().begins_with("en"),"English locale")
    check(g.NAMES.size()==80,"80 localized tracks")
    for i in 80:
        var r=g._tile_rect(i)
        check(r.get_center().x<322 if i%3==0 else r.get_center().x>322,"left-to-right stage order")
        check(g.DISPLAY.get_string_size(g.NAMES[i].to_upper(),HORIZONTAL_ALIGNMENT_LEFT,-1,36).x<=245,"map label: "+g.NAMES[i])
    var mid=g.shape.y*.5
    tick(40)
    await capture("grid")
    click(480,g.shape.y-g.bottom-85)
    check(g.phase==g.Mode.MAP,"stage picker")
    await capture("cup")
    click(766,mid-380)
    check(g.phase==g.Mode.MAP,"locked card")
    click(190,mid-380)
    check(g.stage==0 and g.phase==g.Mode.READY,"leftmost card")
    touch(true)
    var seen=0
    for j in 1370:
        if g.phase!=g.Mode.RUN:break
        if not g.held and g.score<g.turns.size() and g._remaining()<=215:touch(true)
        if g.hooked and g.error>=-absf(g.sim.yaw_speed)/120.:touch(false)
        tick()
        if g.hooked and not g.cue and seen==0:
            seen=1
            touch(true,Vector2(70,g.safe+72))
            check(g.phase==g.Mode.PAUSE,"pause")
            await capture("pause")
            click(710,mid-313)
            check(not g.muted,"sound on")
            click(710,mid-313)
            check(g.muted,"sound off")
            touch(true,Vector2(480,mid+89))
            check(g.hooked and g.phase==g.Mode.RUN,"hold resume")
        if g.hooked and g.cue and seen==1:
            seen=2
            await capture("release")
        if j==208:await capture("points")
        if j==340:await capture("corner")
        if j==619:await capture("nitro")
    check(g.phase==g.Mode.WIN and g.stars==3 and g.perfect==3,"clean stage")
    tick(60)
    await capture("win")
    click(480,mid+89)
    check(g.stage==1,"next stage")
    touch(true)
    touch(false)
    tick(600)
    check(g.phase==g.Mode.RESULT,"miss")
    await capture("miss")
    click(480,mid+224)
    check(g.phase==g.Mode.MAP,"map after crash")
    click(480,mid-380)
    check(g.stage==1 and g.phase==g.Mode.READY,"second card")
    g.unlocked=79
    g.medals.fill(3)
    g.best.fill(55000)
    g._load_stage(79)
    g.score=g.turns.size()
    g.perfect=g.score
    g.points=55000
    g._award()
    tick(60)
    await capture("final")
    click(480,mid+89)
    check(g.phase==g.Mode.MAP,"season end")
    click(g.lobby.box(g,"tab",0).get_center().x,mid-529)
    await capture("full")
    click(766,mid-380)
    check(g.stage==2,"third card")
    for n in g.sounds.values():n.stop()
    g.queue_free()
    g=null
    await process_frame
    await create_timer(.28).timeout
    print("ENGLISH ", "FAIL" if failed else "PASS")
    quit(1 if failed else 0)
