extends RefCounted
# The cable constrains the race line, not the car's attitude. Heading is the
# reference tangent for the release cue. Motion and tire velocities use m/s.
# Wheel indices are FL, FR, RL, RR. Positive yaw is clockwise in screen space.
const PPM=36.0
const FRONT=1.42
const BACK=1.57
const HALF_TRACK=.79
const WHEEL_RADIUS=.34
var motion=Vector2.ZERO
var course=0.
var exit_side_speed=0.
var front_transfer=0.
var drive_input=0.
var release_slip=0.
var loads=[1.,1.,1.,1.]
var wheel_omega=[0.,0.,0.,0.]
var wheel_angle=[0.,0.,0.,0.]
var wheel_slip=[0.,0.,0.,0.]
var slide_speed=[0.,0.,0.,0.]
var wheel_distance=[0.,0.,0.,0.]
var position=Vector2(480,-212)
var heading=0.0
# A straight has a reference heading, plus a controlled angle for lateral travel.
# Only the cable or the release assist changes the reference heading.
var steer_angle:=0.
var steer_rate:=0.
var steer_goal:=0.
var tire_drag:=0.
var windup:=0.
var yaw_accel:=0.
var free_time:=1.
var load_drag:=0.
var speed=0.0
var drift=0.0
var lateral_g=0.0
var slip_power=0.0
var rear_slip=0.0
var acceleration=0.0
var yaw_speed=0.0
var anchor=Vector2.ZERO
var arm=0.0
var rest=0.0
var direction=0.0
var body_yaw=0.0
var body_rate=0.0
var rack=0.0
var reel_speed=0.0
var load_side=0.0
var contact=0.0
var spring_rate=0.0
var spring=0.0
var longitudinal=0.0
var recovery=0.0

# Real distances per terrain unit grow across classes. The sprite is kept
# legible on a phone, independently of the distance scale of a circuit.
const LIMITS=[60,68,75,80,85,90,96,103,110,116,123,130,132,135,138,140,143,145,148,150,156,164,172,180]
const GRIP=[1.0,.92,.85,.78,.72,.68]
const ASSIST=[.35,.25,.15,.05,0.,0.]
var level=0
var limit=60.0/3.6
var grip=1.0
var assist=.35
var units=36.0
var tension=0.0
var storing=0.0
var exit_kick=0.0
var slide_time=.25
var spin_ratio=0.0
var roll=0.0
var grip_loss=0.0
var wheels=[1.0,1.0,1.0,1.0]
var scrub=[0.0,0.0,0.0,0.0]
var previous_drift=0.0
var breakaway=false
var oversteer=0.0

func configure(i:int):
    level=clampi(i,0,LIMITS.size()-1)
    var group=mini(3,int(level/3.0)) if level<12 else (4 if level<20 else 5)
    grip=GRIP[group]
    assist=ASSIST[group]
    limit=LIMITS[level]/3.6
    units=PPM/(1.0+(LIMITS[level]-60)*.0073)

func steer(axis:float,pressed:bool,offset:float,road_angle:float,remaining:float):
    steer_goal=0.
    if direction!=0. or not pressed:return
    var alignment=wrapf(road_angle-heading,-PI,PI)
    var desired=axis*76.-offset
    var response=clampf(5.8*desired/maxf(340.,speed*units),-.33,.33)
    var authority=smoothstep(.04,.31,free_time)*smoothstep(25.,210.,remaining)
    steer_goal=clampf(alignment+response,-.36,.36)*authority

func attach(p:Vector2,radius:float,side:float):
    anchor=p
    direction=side
    rest=radius
    arm=position.distance_to(anchor)
    contact=0.0
    # Preserve part of radial velocity while the winch takes up slack.
    reel_speed=clampf(motion.dot((position-anchor).normalized())*units,-105,105)
    exit_side_speed=0.
    release_slip=0.
    steer_goal=0.
    steer_angle=0.
    steer_rate=0.
    free_time=0.
    recovery=0
    tension=0
    storing=0
    heading=Vector2.UP.angle_to((position-anchor).rotated(side*PI/2))

func detach(window:float,outgoing:float,clean:=false):
    var miss=wrapf(outgoing-heading,-PI,PI)
    recovery=miss*assist if absf(miss)<window else 0.
    slide_time=clampf(.345+(speed*3.6-48.)*.00345,.345,.68)
    exit_kick=clampf(storing*1.15+(.97 if clean else 0.),0.,2.15)
    # Carry radial velocity into the straight. The yaw moment unwinds more
    # slowly than the cable tension, so the tail can still rotate after lift.
    exit_side_speed=motion.dot(Vector2.RIGHT.rotated(heading))
    release_slip=drift
    free_time=0.
    direction=0.0
    tension=0
    yaw_speed=0

func steer_at(side:float)->float:
    return rack*(1.+.066*side*signf(rack))

func _weight_transfer(dt:float):
    # Entry braking and the initial pull over the front axle load the nose.
    # Lateral transfer unloads the inside pair. Total normal load stays at 4.
    var entry=windup*(1.-smoothstep(.19,.51,contact)) if direction!=0. else 0.
    var transfer=clampf(-longitudinal*.014+.082*entry,-.19,.255)
    front_transfer=lerpf(front_transfer,transfer,1.-exp(-dt*18.))
    var roll_load=clampf(load_side*.138,-.36,.36)
    loads[0]=1.+front_transfer+roll_load
    loads[1]=1.+front_transfer-roll_load
    loads[2]=1.-front_transfer+roll_load
    loads[3]=1.-front_transfer-roll_load

func _contacts(dt:float):
    var forward=motion.dot(Vector2.UP.rotated(body_yaw))
    var lateral=motion.dot(Vector2.RIGHT.rotated(body_yaw))
    var rear_use=0.
    var driven=0.
    var sliding=smoothstep(.04,.44,absf(drift))
    var throttle=clampf(longitudinal*.056,0.,1.)
    if direction!=0.:
        var squeeze=smoothstep(.045,.36,contact)
        throttle=lerpf(.045,.68+.19*tension+.12*sliding,squeeze)
    elif free_time<.5:
        throttle=maxf(throttle,.91*(1.-smoothstep(.15,.5,free_time)))
    drive_input=lerpf(drive_input,throttle,1.-exp(-dt*12.))
    for i in 4:
        var side=1.0 if i%2==1 else -1.0
        var rear=i>=2
        var weight=loads[i]
        var steer=0. if rear else steer_at(side)
        # Velocity at the hub = velocity of the centre + yaw cross lever arm.
        var u=forward-side*HALF_TRACK*body_rate
        var v=lateral+(-BACK if rear else FRONT)*body_rate
        var rolling=maxf(0.,u*cos(steer)+v*sin(steer))
        var across=v*cos(steer)-u*sin(steer)
        var surface=rolling
        if rear:
            # Limited coupling across the rear axle. A lightly loaded tire can
            # spin faster than its neighbour. Tire radius is independent of zoom.
            var excess=drive_input*(.055+sliding*(.178+.095*(1.-grip)))
            excess*=clampf(1.+.44*(1.-weight),.77,1.30)
            var target=lerpf(rolling,speed,sliding*.96)+speed*excess
            var previous=wheel_omega[i]*WHEEL_RADIUS
            var response=19.+9.*weight
            surface=lerpf(previous,target,1.-exp(-dt*response))
            driven+=surface
        wheel_omega[i]=surface/WHEEL_RADIUS
        wheel_angle[i]=fposmod(wheel_angle[i]+wheel_omega[i]*dt,TAU)
        wheel_distance[i]=fposmod(wheel_distance[i]+surface*dt,16.)
        var slip=surface-rolling
        wheel_slip[i]=slip/maxf(3.,rolling)
        slide_speed[i]=sqrt(across*across+slip*slip)
        var traction=grip*pow(weight,.83)
        var demand=slide_speed[i]/maxf(3.,speed)
        var used=demand/maxf(.25,traction)
        wheels[i]=traction/sqrt(1.+used*used*1.65)
        # Dissipated power increases with both slip velocity and normal force.
        # Soft compression preserves inside/outside contrast at high speeds.
        var work=maxf(0.,slide_speed[i]-.58)*pow(weight,.88)
        var energy=1.22*work/(work+6.6)
        scrub[i]=lerpf(scrub[i],energy,1.-exp(-dt*(19. if energy>scrub[i] else 11.)))
        if rear:rear_use+=used
    spin_ratio=clampf((driven*.5-speed)/maxf(4.,speed),0.,.56)
    grip_loss=clampf(rear_use*.5,0,1.15)
    slip_power=(scrub[2]+scrub[3])*.5

# This integrator also runs on a short-lived copy to time the white ring.
func travel(dt:float,target_speed:float):
    var old=speed
    var wanted=target_speed
    # Forward energy lost to loaded, sliding rear tires. It decays gradually
    # after detaching, even when the driver has earned an exit impulse.
    var demand=smoothstep(.045,.65,absf(rear_slip))*clampf(slip_power,0.,1.)
    tire_drag=lerpf(tire_drag,demand,1.-exp(-dt*(9.6 if demand>tire_drag else 5.3)))
    load_drag=tire_drag*(.62+.38*minf(1.,absf(load_side)*.5))
    if direction!=0:
        contact+=dt
        var radius_factor=clampf((rest-500.)/360.,0.,1.)
        wanted=minf(target_speed,limit*(.794+.052*radius_factor-.065*(1.-grip)-.042*load_drag))
    var thrust=(14.8 if speed<8.5 else 9.4)*(1.+(limit-16.67)*.018)
    var drag=9.4+(limit-16.67)*.37+3.7*absf(sin(rear_slip))+2.6*load_drag
    thrust*=1.-.235*load_drag
    if direction==0 and exit_kick>0:
        var impulse=exit_kick*(1.-exp(-dt*9.5))
        speed+=impulse
        exit_kick-=impulse
        wanted+=exit_kick*.9
    speed=move_toward(speed,wanted,(thrust if wanted>speed else drag)*dt)
    acceleration=(speed-old)/dt
    longitudinal=lerpf(longitudinal,acceleration,1-exp(-dt*8))
    if direction!=0:
        var radial=(position-anchor).normalized()
        var g=speed*speed*units/(rest*9.81)
        var stretch=clampf((5.8+g*6.2)/grip,0.,53.)
        # Bring the radial spring in over the first 90 ms of contact. The
        # sudden extension of a fully loaded cable would produce a false skid.
        var pickup=smoothstep(0.,.09,contact)
        reel_speed+=((rest+stretch-arm)*110.*pickup-17.9*reel_speed)*dt
        # Keep the internal winch velocity in step with the actual arm.
        # An offset approach must not accumulate hidden radial momentum.
        reel_speed=clampf(reel_speed,-184.,179.)
        var radial_speed=reel_speed
        arm+=radial_speed*dt
        tension=clampf((g*.124+maxf(0,arm-rest)*.008)*smoothstep(0.,.092,contact),0.,1.)
        storing=maxf(storing,tension)
        yaw_speed=direction*speed*units/arm
        radial=radial.rotated(yaw_speed*dt)
        position=anchor+radial*arm
        heading=Vector2.UP.angle_to(radial.rotated(direction*PI/2))
        motion=Vector2.UP.rotated(heading)*speed+radial*(radial_speed/units)
    else:
        var residual=recovery*(1-exp(-dt*22))
        recovery-=residual
        heading+=residual
        free_time+=dt
        # A critical spring prevents a steering reversal from moving the body sideways instantly.
        var frequency=17.5 if absf(steer_goal)>.001 else 15.5
        steer_rate+=((steer_goal-steer_angle)*frequency*frequency-2.*frequency*steer_rate)*dt
        steer_angle+=steer_rate*dt
        yaw_speed=0.
        exit_side_speed*=exp(-dt*(8.+6.*grip))
        motion=Vector2(exit_side_speed,-speed).rotated(heading+steer_angle)
        position+=motion*units*dt
    course=Vector2.UP.angle_to(motion) if motion.length_squared()>.0001 else heading

func advance(dt:float,target_speed:float):
    travel(dt,target_speed)
    # Corner load builds after cable pickup. The solver still uses the exact arc
    # for the white release cue, independent of body rotation.
    windup=smoothstep(0.,.164,contact) if direction!=0 else 0.
    lateral_g=speed*(yaw_speed*windup+.52*steer_rate)/9.81
    var lateral=clampf(lateral_g,-2.9,2.9)
    load_side=lerpf(load_side,lateral,1-exp(-dt*9.))
    spring_rate+=((lateral-spring)*122.-13.8*spring_rate)*dt
    spring+=spring_rate*dt
    roll=clampf(spring*.86,-2.9,2.9)
    _weight_transfer(dt)
    # A restoring moment follows the race line. Bias it with tire capacity,
    # entry pitch and drive torque so breakaway builds over several ticks.
    var front_grip=(wheels[0]+wheels[1])*.5
    var rear_grip=(wheels[2]+wheels[3])*.5
    var balance=clampf((front_grip-rear_grip)/grip,-.55,.8)
    var lock=smoothstep(.4,4.6,absf(lateral_g))
    var ramp=smoothstep(.015,.355,contact)*smoothstep(2.,11.,speed)
    var beta=direction*(.347+.177*lock+(1.-grip)*.54+.062*grip_loss
        +.091*balance+.067*drive_input+.126*front_transfer)*ramp
    if direction!=0.:
        beta+=direction*oversteer*.52
    else:
        # Keep some of the slip target through the first instant of release.
        beta=release_slip*(1.-smoothstep(0.,slide_time*.4,free_time))*.65
    var omega=10.4 if direction!=0 else 3.78/slide_time
    if direction==0.:omega=lerpf(omega,13.8,smoothstep(.12,.59,free_time))
    var damping=(.93 if direction!=0 else .96)*omega*2.
    var feed=yaw_speed*(.56+.44*windup)+.67*steer_rate
    # Follow the velocity vector while the arm is retracting or stretching.
    # Otherwise an inside entry adds the radial slip to the requested yaw.
    var target=course+beta
    var moment=omega*omega*wrapf(target-body_yaw,-PI,PI)+damping*(feed-body_rate)
    yaw_accel=lerpf(yaw_accel,clampf(moment,-40.,40.),1.-exp(-dt*38.))
    body_rate=clampf(body_rate+yaw_accel*dt,-5.,5.)
    body_yaw+=body_rate*dt
    previous_drift=drift
    drift=wrapf(body_yaw-course,-PI,PI)
    breakaway=absf(drift)>deg_to_rad(60.)
    var u=maxf(.7,motion.dot(Vector2.UP.rotated(body_yaw)))
    var v=motion.dot(Vector2.RIGHT.rotated(body_yaw))
    rear_slip=atan2(BACK*body_rate-v,u)
    var front_flow=atan2(v+FRONT*body_rate,u)
    var turn_in=direction*.18*(1.-smoothstep(.045,.245,contact))
    var steering=clampf(front_flow*.92-.16*drift+turn_in,-.54,.54)
    if direction==0.:steering=clampf(steering+.65*steer_angle+.07*steer_rate,-.54,.54)
    rack=move_toward(rack,steering,minf(4.5,17.*absf(steering-rack))*dt)
    _contacts(dt)

func duplicate_sim():
    # Keep every integrated value in the cue forecast. Clone per-wheel arrays
    # as well so running the forecast can never advance the live car.
    var copy=get_script().new()
    for item in get_property_list():
        if not (item.usage & PROPERTY_USAGE_SCRIPT_VARIABLE):continue
        var value=get(item.name)
        copy.set(item.name,value.duplicate() if value is Array else value)
    return copy
