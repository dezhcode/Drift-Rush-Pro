extends SceneTree
# Continuity, sustained slip, countersteer in both directions, grip recovery.
func _initialize():
    call_deferred("go")
func go():
    var ok=true
    for side in [-1,1]:
        var d=load("res://dynamics.gd").new()
        var dt=1./120
        for i in 240:d.advance(dt,16.5)
        var approach=d.speed
        d.attach(d.position+Vector2(350*side,0),350,side)
        var peak=0.0
        var max_step=0.0
        var counter=0.0
        var last=0.0
        var inward=0.0
        for i in 88:
            d.advance(dt,16.5)
            max_step=maxf(max_step,absf(d.body_yaw-last))
            last=d.body_yaw
            peak=maxf(peak,d.drift*side)
            inward=maxf(inward,d.rack*side)
            if d.drift*side>.34 and d.rack*side<-.23:counter+=dt
        print("side ",side," straight ",approach," exit ",d.speed," peak slip deg ",rad_to_deg(peak)," counter sec ",counter," steer deg ",rad_to_deg(d.rack)," peak turn-in deg ",rad_to_deg(inward))
        ok=ok and d.speed<approach and peak>.40 and peak<.9 and counter>.18 and inward>0
        d.detach(.2,d.heading+.04*side)
        ok=ok and last==d.body_yaw
        for i in 130:
            d.advance(dt,16.5)
            max_step=maxf(max_step,absf(d.body_yaw-last))
            last=d.body_yaw
        ok=ok and max_step<.041 and absf(d.rack)<.02 and absf(d.drift)<.02
        print("maximum yaw step ",rad_to_deg(max_step)," free slip ",d.drift)
    # No steering with neutral input, and bounded release assist throughout Season 01.
    var last_speed=0.
    var last_grip=1.
    var last_slide=0.
    for stage in 80:
        var car=load("res://dynamics.gd").new()
        car.configure(stage)
        ok=ok and car.limit>=last_speed and car.grip<=last_grip
        last_grip=car.grip
        last_speed=car.limit
        car.speed=car.limit
        var start_x=car.position.x
        for j in 24:car.advance(1./120.,car.limit)
        ok=ok and is_equal_approx(car.position.x,start_x)
        car.attach(car.position+Vector2(350,0),350,1)
        for j in 34:car.advance(1./120.,car.limit)
        ok=ok and car.wheels[0]!=car.wheels[1] and car.tension>0.
        var start=car.heading
        car.detach(.13,start+.08,true)
        ok=ok and car.slide_time>=last_slide and car.exit_kick>0.
        last_slide=car.slide_time
        for j in 144:car.advance(1./120.,car.limit)
        var correction=car.heading-start
        ok=ok and car.assist>0. and absf(correction-.08*car.assist)<.00001
    var spin=load("res://dynamics.gd").new()
    # Keep the original extreme 180 km/h, low-grip stress test outside Normal.
    spin.configure(59)
    spin.limit=180./3.6
    spin.units=spin.PPM/(1.+120.*.0073)
    spin.grip=.68
    spin.speed=spin.limit
    spin.attach(spin.position+Vector2(360,0),360,1)
    for j in 60:spin.advance(1./120.,spin.limit)
    ok=ok and not spin.breakaway
    spin.oversteer=1.
    for j in 22:spin.advance(1./120.,spin.limit)
    ok=ok and spin.breakaway
    print("Peak after excessive hold ",rad_to_deg(spin.drift),"°, spinout ",spin.breakaway)
    print("HANDLING ", "PASS" if ok else "FAIL")
    quit(0 if ok else 1)
