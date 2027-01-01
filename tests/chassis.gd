extends SceneTree
# Test haptic settings, lighting states and load transfer in the live scene.
var g
var failed=false
func _initialize():
    call_deferred("go")
func check(ok,what):
    if not ok:
        print("FAIL ",what)
        failed=true
func touch(on,xy=Vector2(300,1000)):
    var e=InputEventScreenTouch.new()
    e.index=0
    e.pressed=on
    e.position=g.to_global(xy)
    g._input(e)
func click(p):
    touch(true,p)
    touch(false,p)
func go():
    g=load("res://rush.tscn").instantiate()
    root.add_child(g)
    g.can_save=false
    g.set_physics_process(false)
    g.muted=true
    g._load_stage(0)
    await process_frame
    check(g.lighting.size()==32,"plate count")
    for plate in g.lighting:
        check(plate and plate.get_size()==Vector2(288,498),"plate size")
    check(g.SURFACE.get_size()==Vector2(288,498),"surface size")
    print("Paint parameters ",g.material.shader.get_shader_uniform_list().size())
    print("Flow parameters ",g.tiles[0].material.shader.get_shader_uniform_list().size())
    click(Vector2(830,72))
    var m=g.shape.y*.5
    g.haptics=2
    for level in [3,0,1,2]:
        g.ride.buzz_lock=0.
        click(Vector2(655,m+300))
        check(g.haptics==level and g.muted,"independent haptics control")
        check((g.ride.buzz_lock==0.)==(level==0),"vibration gate")
    click(Vector2(277,m+300))
    check(not g.muted and g.haptics==2,"sound toggle")
    click(Vector2(480,m+448))
    g.muted=true
    for rate in [60.,120.]:
        g._load_stage(23)
        var peak=0.
        var pitch=0.
        var brake=0.
        var hit=0.
        var bounce=0.
        var lights=0.
        var offset=0.
        var previous=-1
        var changed=0
        var in_tunnel=false
        var recapture=0
        touch(true)
        for i in int(rate*19.):
            if g.phase!=g.Mode.RUN:break
            if g.hooked and g.error>=-absf(g.sim.yaw_speed)/(2.*rate):
                touch(false)
                if g.ride.release_after>0.:recapture+=1
            if not g.held and g._remaining()<190:touch(true)
            g._physics_process(1./rate)
            peak=maxf(peak,absf(g.ride.lean.x))
            pitch=maxf(pitch,absf(g.ride.pitch))
            brake=maxf(brake,g.ride.brake)
            hit=maxf(hit,g.ride.grip_hit)
            bounce=maxf(bounce,absf(g.ride.road_noise))
            offset=maxf(offset,g.ride.offset.length())
            lights=maxf(lights,g.tunnel)
            if g.current_plate!=previous:
                changed+=1
                previous=g.current_plate
            if i%29==0:
                g.queue_redraw()
                await process_frame
            if g.tunnel>.99:
                in_tunnel=true
                check(g.lamp_origin>0.,"lamp reference")
            if in_tunnel and g.tunnel<.01:break
        print("Rate ",rate," lean ",peak," pitch ",pitch," brake ",brake," grip ",hit," motion ",bounce," offset ",offset," lamps ",lights," light changes ",changed)
        check(peak>.08 and pitch>1. and brake>.48,"load transfer and brake lamps")
        check(hit>.7 and bounce>.04 and offset<8.,"grip recovery and body bounds")
        check(changed>=24 and in_tunnel and g.tunnel<.01,"light cycle and tunnel exit")
        check(recapture>=2,"perfect exit feedback")
        g._reset()
        check(g.ride.offset==Vector2.ZERO and g.ride.release_after==0. and g.ride.brake==0.,"reset")
    print("CHASSIS ", "FAIL" if failed else "PASS")
    g.queue_free()
    await process_frame
    await create_timer(.3).timeout
    quit(1 if failed else 0)
