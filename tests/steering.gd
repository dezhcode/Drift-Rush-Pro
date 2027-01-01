extends SceneTree
# Drive the same touch paths as on Android, including second fingers and OS cancellation.
var g
var failed=false
var road=Vector2(443.,725.)

func _initialize():
    call_deferred("go")

func check(ok,what):
    if not ok:
        print("FAIL ",what)
        failed=true

func touch(id,down,p,cancel=false):
    var e=InputEventScreenTouch.new()
    e.index=id
    e.pressed=down
    e.canceled=cancel
    e.position=g.to_global(p)
    g._input(e)

func drag(id,p):
    var e=InputEventScreenDrag.new()
    e.index=id
    e.position=g.to_global(p)
    g._input(e)

func tick(n,hz=60.):
    for i in n:g._physics_process(1./hz)

func launch():
    if g.stage==3:g._reset()
    else:g._load_stage(3)
    touch(0,true,road)
    touch(0,false,road)

func go():
    g=load("res://rush.tscn").instantiate()
    root.add_child(g)
    g.can_save=false
    g.set_physics_process(false)
    g.muted=true
    await process_frame
    var old_grip=Vector2(480.,g.shape.y-254.)
    for sensor in ["gyroscope","accelerometer","gravity"]:
        check(ProjectSettings.get_setting("input_devices/sensors/enable_"+sensor,false),sensor+" enabled")
    check(not g.has_method("_wheel_hud") and not g.has_method("_rail_hit"),"free playfield")
    var z=Vector3.ZERO
    var straight=Vector3(0.,-9.81,0.)
    var filter=preload("res://tilt.gd").new()
    for hz in [60.,120.]:
        for pitch in [0.,.57,PI*.5]:
            var ref=straight.rotated(Vector3.RIGHT,pitch)
            var spin_axis=Vector3.FORWARD.rotated(Vector3.RIGHT,pitch)
            for sign_x in [-1.,1.]:
                # Negative Z rate turns a vertical phone clockwise. Gravity lags by one sample.
                filter.calibrate(ref,z)
                filter.step(1./hz,spin_axis*sign_x*4.,ref,z)
                check(filter.down.x*sign_x>.01,"angular prediction")
                for k in int(hz*.65):filter.step(1./hz,z,ref,z)
                check(filter.axis==0.,"bias removed")
                var banked=ref.rotated(spin_axis,-sign_x*deg_to_rad(20.))
                Input.set_gravity(ref)
                Input.set_gyroscope(z)
                launch()
                for k in int(hz*.7):
                    var a=minf(.349,(k+1.)*2./hz)
                    Input.set_gyroscope(spin_axis*sign_x*(2. if a<.349 else 0.))
                    Input.set_gravity(ref.rotated(spin_axis,-sign_x*a))
                    tick(1,hz)
                check(g.tilt.axis*sign_x>.98,"full tilt response")
                check((g.car.x-480.)*sign_x>34. and absf(g.car.x-480.)<42.,"travel during launch")
                tick(int(hz*.56),hz)
                check((g.car.x-480.)*sign_x>67. and absf(g.car.x-480.)<88.,"lane reached")
                check(not g.held and not g.hooked,"tilt alone never catches")
                Input.set_gravity(ref)
                tick(int(hz*.87),hz)
                check(absf(g.tilt.axis)<.01 and absf(g.car.x-480.)<8.,"return to centre")
                await process_frame
                filter.calibrate(z,ref)
                for k in int(hz*.5):filter.step(1./hz,z,z,banked)
                check(filter.axis*sign_x>.98,"accelerometer fallback")
                for k in int(hz*.5):filter.step(1./hz,z,z,z)
                check(filter.axis==0.,"missing input")
    Input.set_gravity(z)
    Input.set_accelerometer(z)
    Input.set_gyroscope(z)
    launch()
    tick(10)
    check(g.car.x==480. and not g.tilt.centred,"no sensors")
    var neutral=straight.rotated(Vector3.BACK,.13)
    Input.set_gravity(neutral)
    tick(5)
    check(absf(g.tilt.centre-.13)<.001 and g.tilt.axis==0.,"first live reading")
    for k in 50:
        Input.set_gravity(neutral.rotated(Vector3.BACK,.025*sin(k*.15)))
        tick(1)
    check(g.tilt.axis==0. and not g.steering_line,"ignore hand jitter")
    Input.set_gravity(straight)
    tick(20)
    check(g.tilt.axis<-.18,"relative steering")
    g._pause()
    check(g.tilt.axis==0. and not g.steering_line,"pause")
    g._resume(1)
    tick(20)
    check(absf(g.tilt.centre)<.001 and g.tilt.axis==0.,"resume recalibrates")
    # Replay the same straight twice. Tilt changes during the drift cannot change the exit.
    var expected=[]
    for move in [false,true]:
        Input.set_gravity(straight)
        Input.set_gyroscope(z)
        launch()
        tick(3)
        touch(4,true,old_grip)
        drag(4,old_grip+Vector2(175,0))
        check(g.held and g.pointer==4 and not g.steering_line,"hold on former rail")
        for j in 290:
            if g.hooked:break
            tick(1)
        check(g.hooked and g.held,"cable latched")
        touch(8,true,road)
        touch(8,false,road)
        check(g.hooked and g.held and g.pointer==4,"only original touch releases")
        if move:Input.set_gravity(straight.rotated(Vector3.BACK,-.36))
        for j in 440:
            if g.cue:break
            tick(1)
            check(not g.steering_line and absf(g.sim.steer_angle)<.00001,"no steering around anchor")
        check(g.cue and g.sim.load_drag>.10,"cue")
        if move:check(g.tilt.axis<-.98,"sensor observed while hooked")
        tick(12)
        touch(4,false,road)
        var sample=[g.car,g.score,g.perfect,g.points,g.sim.heading,g.sim.speed,g.age]
        print("Exit ",sample)
        await process_frame
        if move:check(sample==expected,"same drift path, timing, score and release")
        else:expected=sample
        check(g.phase==g.Mode.RUN and g.score==1 and not g.hooked,"exit")
        tick(10)
        check(g.steering_line==move,"steering resumes")
    Input.set_gravity(straight)
    launch()
    Input.set_gravity(straight.rotated(Vector3.BACK,.37))
    tick(312)
    check(g.score==0 and not g.hooked and g.phase in [g.Mode.CRASH,g.Mode.RESULT],"tilt cannot auto drift")
    Input.set_gravity(straight)
    launch()
    touch(1,true,old_grip)
    for j in 300:
        if g.hooked:break
        tick(1)
    check(g.hooked,"press in former grip area")
    touch(1,false,road,true)
    check(g.phase==g.Mode.PAUSE and g.hooked and g.score==0,"OS cancel keeps hook paused")
    g._reset()
    check(g.tilt.axis==0. and not g.tilt.centred and not g.held and not g.hooked,"reset")
    g.tunnel=0.
    var levels=[]
    for sky in 4:
        g.daylight=sky
        levels.append(g._lamp_level())
    check(levels[1]==0. and levels[2]>levels[0] and levels[2]<levels[3] and levels[3]==1.,"ambient lamps")
    g.daylight=1
    var previous=0.
    for i in 101:
        g.tunnel=i*.01
        var now=g._lamp_level()
        check(now>=previous and now-previous<.025,"tunnel fade")
        previous=now
    check(previous==1. and g.LOW_BEAM.get_size()==Vector2(192,384),"projectors")
    for a in g.sounds.values():a.stop()
    g.queue_free()
    await process_frame
    await create_timer(.48).timeout
    print("STEERING ", "FAIL" if failed else "PASS")
    quit(1 if failed else 0)
