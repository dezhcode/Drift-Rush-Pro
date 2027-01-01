extends SceneTree
# Replay the two elevations through both loop directions. No filesystem saves.
var g
var failed=false
var maxjump=0.
var bounds=[10000.,10000.,0.,0.]
var jump_info=""
func _initialize():
    call_deferred("go")
func check(ok,note):
    if not ok:
        if not failed:print("FAIL ",note)
        failed=true

func go():
    g=load("res://rush.tscn").instantiate()
    root.add_child(g)
    g.can_save=false
    g.set_physics_process(false)
    g.muted=true
    await process_frame
    var cache=[]
    for i in [3,6,8,9,1,0,2]:cache.append(load("res://art/valley%d.png"%i))
    for stage in [13,5,3,6]:
        g._load_stage(stage)
        for height in [1560,2134]:
            g.shape=Vector2(960,height)
            g.bottom=124 if height==1560 else 0
            g.safe=88 if height==1560 else 0
            g._reset()
            g._button(true,Vector2(150,870),1)
            var seen_lower=false
            var seen_upper=false
            var under_distance=0.
            var peak_y=0.
            var arc=0.
            var backtrack=0.
            var timing=0
            var old_screen=g.frame_tf*(g.view+g.car)
            var old_score=0
            var car_bounds=0.
            var hook_time=0.
            for j in 1450:
                if g.phase!=g.Mode.RUN or g.score==3:break
                if not g.held and g._remaining()<=195:g._button(true,Vector2(156,634),1)
                if g.cue and g.hooked:
                    timing+=1
                    if timing>=(13 if stage<12 else 10):
                        g._button(false,Vector2.ZERO,1)
                        timing=0
                var prev=g.cursor.distance
                g._drive(1./120)
                g._drive(1./120)
                check(g.cursor.distance+.1>=prev and g.cursor.distance-prev<33.,"chainage increment")
                g._camera(1./60)
                peak_y=maxf(peak_y,-g.car.y)
                backtrack=maxf(backtrack,peak_y+g.car.y)
                var screen=g.frame_tf*(g.view+g.car)
                car_bounds=maxf(car_bounds,absf(screen.x-480.))
                var jump=old_screen.distance_to(screen)
                if jump>maxjump:
                    maxjump=jump
                    jump_info=str([height,stage+1,j,old_score,g.score,old_screen,screen,g._remaining()])
                old_screen=screen
                old_score=g.score
                check(screen.x>=120. and screen.x<=840. and screen.y<g._hud_limit()-194.,"car framing")
                if g.hooked:
                    var h=g.frame_tf*(g.view+g.hub)
                    bounds[0]=minf(bounds[0],h.x)
                    bounds[1]=minf(bounds[1],h.y-g.safe)
                    bounds[2]=maxf(bounds[2],h.x)
                    bounds[3]=maxf(bounds[3],h.y-g._hud_limit()+240.)
                    check(h.x>=66. and h.x<=894. and h.y>=g.safe+201. and h.y<=g._hud_limit()-101.,str(["hub framing",stage+1,j,h,g._hud_limit()]))
                    if g.score==0:
                        hook_time=g.sim.contact
                        arc+=g.sim.speed*g.sim.units/60.
                if g.crossings.size()>0 and g.crossings[0].index==0:
                    var bridge=g.crossings[0]
                    if g.car.distance_to(bridge.centre)<100.:
                        if g.score==0:
                            check(g.under_deck>.9 and g._is_below(bridge),"lower road")
                            seen_lower=true
                            under_distance=g.cursor.distance
                        elif g.score==1:
                            check(g.under_deck<.01 and not g._is_below(bridge),"upper road")
                            check(g.cursor.distance-under_distance>3300.,"wrong branch")
                            seen_upper=true
                if j%150==0:await process_frame
            check(g.score==3 and g.phase==g.Mode.RUN,"complete three arcs")
            if stage==13 or stage==5:
                check(seen_lower and seen_upper and backtrack>1000. and hook_time>3.5,"loop completion")
            elif stage==3:check(seen_lower and not seen_upper,"one-way underpass")
            print("Stage ",stage+1," height ",height," first drift ",snappedf(arc,.1)," units / ",snappedf(hook_time,.01)," s, reverse Y ",int(backtrack)," below ",seen_lower," above ",seen_upper," lateral ",int(car_bounds))
    print("Maximum screen step ",maxjump," ",jump_info," hub extents ",bounds)
    check(maxjump<22., "camera step")
    print("CROSSINGS ", "FAIL" if failed else "PASS")
    for a in g.sounds.values():a.stop()
    cache.clear()
    g.queue_free()
    await process_frame
    await create_timer(.38).timeout
    quit(1 if failed else 0)
