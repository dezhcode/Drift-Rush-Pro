extends SceneTree
# Fixed radius benchmark independent of route art, plus scene integration.
const Dynamics=preload("res://dynamics.gd")
const STEP=1./120.
var failed=false

func _initialize():
    call_deferred("go")

func check(ok,msg):
    if not ok:
        print("FAIL ",msg)
        failed=true

func corner(stage,side):
    var sim=Dynamics.new()
    sim.configure(stage)
    for k in 540:sim.advance(STEP,sim.limit)
    check(absf(sim.spin_ratio)<.002 and sim.slip_power<.002,"no resting cruise slip")
    var entry=sim.position
    sim.attach(entry+Vector2(650.*side,0),650.,side)
    var max_step=0.
    var outside=2 if side>0 else 3
    var inside=5-outside
    var load=0.
    var initial=0.
    var probe
    for k in 144:
        var old_yaw=sim.body_yaw
        var old_pos=sim.position
        sim.advance(STEP,sim.limit)
        max_step=maxf(max_step,absf(sim.body_yaw-old_yaw))
        var displacement=sim.position-old_pos
        check(absf(displacement.angle_to(sim.motion))<.025,"velocity tracks position")
        check(absf(sim.loads[0]+sim.loads[1]+sim.loads[2]+sim.loads[3]-4.)<.00001,"load conservation")
        check(sim.loads.min()>.36,"positive contact patch")
        if k==11:
            initial=absf(rad_to_deg(sim.drift))
            check(initial<9. and sim.rack*side>0.,"gentle turn in")
        if k==32:
            load=sim.front_transfer
            check(load>.13 and sim.wheels[0]+sim.wheels[1]>sim.wheels[2]+sim.wheels[3],"nose grip on entry")
        if k==48:
            # Prediction must not mutate any state, including wheels or marks.
            var snapshot=sim.wheel_angle.duplicate()
            probe=sim.duplicate_sim()
            probe.advance(STEP,sim.limit)
            check(snapshot==sim.wheel_angle and probe.wheel_angle!=snapshot,"independent predictor storage")
            for n in 32:probe.advance(STEP,sim.limit)
        if k==81:
            check(probe.position==sim.position and probe.drift==sim.drift and probe.wheel_angle==sim.wheel_angle,"forecast matches live state")
    var drift=rad_to_deg(sim.drift)*side
    var ratio_left=sim.wheel_omega[2]*sim.WHEEL_RADIUS/sim.speed
    var ratio_right=sim.wheel_omega[3]*sim.WHEEL_RADIUS/sim.speed
    check(drift>23. and drift<56. and max_step<.044,"progressive stable yaw")
    check(absf(sim.rack)>.34 and sim.rack*side<0.,"opposing front wheels")
    check(minf(ratio_left,ratio_right)>1.11 and absf(ratio_left-ratio_right)>.01,"independent driven wheels")
    check(sim.wheel_omega[2]>sim.wheel_omega[0] and sim.wheel_omega[3]>sim.wheel_omega[1],"powered rear axle")
    check(sim.loads[outside]>sim.loads[inside] and sim.scrub[outside]>sim.scrub[inside],"asymmetric tire work")
    var yaw=sim.body_yaw
    sim.detach(.15,sim.heading,true)
    for k in 24:
        sim.advance(STEP,sim.limit)
        if k==3:check((sim.body_yaw-yaw)*side>0.,"tail continues after lift")
    var tail=rad_to_deg(sim.drift)*side
    check(tail>9. and tail<drift,"controlled exit at 200 ms")
    for k in 144:sim.advance(STEP,sim.limit)
    check(absf(sim.drift)<.009 and absf(sim.rack)<.009,"steering recovery")
    print("Stage %02d side %+d | front +%.1f%% | slip 100 ms / settled / 200 ms out = %.1f / %.1f / %.1f deg | rears %.3f / %.3f x road"%[stage+1,side,load*100.,initial,drift,tail,ratio_left,ratio_right])

func go():
    for stage in [0,11,23]:
        for side in [-1,1]:corner(stage,side)
    var game=load("res://rush.tscn").instantiate()
    root.add_child(game)
    game.can_save=false
    game.set_physics_process(false)
    game.quality=1
    game.muted=false
    game._load_stage(23)
    # Maintain the 0.15.0 180-km/h stress fixture independently of the
    # imported Normal campaign's slower stage profiles. No game code uses it.
    game.sim.limit=180./3.6
    game.sim.units=game.sim.PPM/(1.+120.*.0073)
    game.sim.grip=.68
    game.sim.assist=0.
    game._button(true,Vector2(150,870),1)
    var wind=0.
    var growl=0.
    var kick=0.
    var lag=0.
    var nose=0.
    var roll=0.
    var skew=0.
    for tick in 490:
        game._physics_process(1./60.)
        lag=maxf(lag,game.ride.camera_lag)
        kick=maxf(kick,absf(game.ride.shift_kick))
        wind=maxf(wind,game.sounds.air.volume_linear)
        growl=maxf(growl,game.native_player.volume_linear)
        if game.hooked:
            nose=maxf(nose,game.ride.pitch)
            roll=maxf(roll,absf(game.sim.roll))
            skew=maxf(skew,absf(game.temp[0]-game.temp[1]))
            if game.sim.contact>1.0:break
        if tick%36==0:await process_frame
    check(game.hooked and game.phase==game.Mode.RUN,"actual corner reached")
    check(wind>.25 and growl>.55 and not game.native_failed and game.gear>1,"speed-dependent mix")
    check(lag>12. and kick>.35 and nose>2. and roll>1.,"chassis feedback")
    check(skew>.07 and game.smoke.size()>1 and game.smoke.size()<=92,"two tire temperatures and smoke budget")
    check(game.marks.size()>5 and absf(game.marks[-1][4]-game.marks[-1][6])>.04,"per-tire tracks")
    print("Camera lag %.1f px, shift %.2f, nose %.2f, roll %.2f, wind %.2f, native engine %.2f, heat difference %.2f, %d puffs, %d mark pairs"%[lag,kick,nose,roll,wind,growl,skew,game.smoke.size(),game.marks.size()])
    game._reset()
    check(game.sim.wheel_angle==[0.,0.,0.,0.] and game.marks.is_empty() and game.smoke.is_empty() and game.ride.camera_lag==0.,"restart")
    for player in game.sounds.values():player.stop()
    game.queue_free()
    await process_frame
    await create_timer(.3).timeout
    print("SIMCADE ", "FAIL" if failed else "PASS")
    quit(1 if failed else 0)
