extends RefCounted
# Constrained arcade drift. Linear velocity, body yaw, front steering rack
# and rear contact patch slip are independent. Distances are in track units.
const PPM=36.0
const FRONT=1.42
const BACK=1.57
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
var tire_phase=0.0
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
    reel_speed=clampf(Vector2.UP.rotated(heading+steer_angle).dot((position-anchor).normalized())*speed*units,-105,105)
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
    free_time=0.
    direction=0.0
    tension=0
    yaw_speed=0

func _contacts(dt:float):
    # Split static load, longitudinal transfer and roll across four patches.
    var roll_load=clampf(load_side*.142,-.39,.39)
    var pitch=clampf(longitudinal*.013,-.18,.18)
    var forward=maxf(.85,speed*cos(drift))
    var cross=-speed*sin(drift)
    var rear_use=0.
    for i in 4:
        var side=1.0 if i%2==1 else -1.0
        var rear=i>=2
        var weight=clampf(1.0-side*roll_load+(pitch if rear else -pitch),.42,1.58)
        var local_long=maxf(.8,forward-side*.79*body_rate)
        var angle=atan2(cross+(-BACK if rear else FRONT)*body_rate,local_long)
        if not rear:angle-=rack
        # Saturating combined lateral/drive slip with load sensitivity.
        var traction=grip*pow(weight,.83)
        var wheelspin=spin_ratio if rear else 0.
        var demand=Vector2(sin(angle),wheelspin).length()
        var used=demand/maxf(.25,traction)
        wheels[i]=traction/sqrt(1.+used*used*1.65)
        var energy=clampf(demand*minf(speed,30.)*.125*sqrt(weight),0,1.18)
        scrub[i]=lerpf(scrub[i],energy,1.-exp(-dt*(27 if energy>scrub[i] else 19)))
        if rear:rear_use+=used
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
    tire_phase=fposmod(tire_phase+speed*units*dt,8.0)
    if direction!=0:
        var radial=(position-anchor).normalized()
        var g=speed*speed*units/(rest*9.81)
        var stretch=clampf((5.8+g*6.2)/grip,0.,53.)
        reel_speed+=((rest+stretch-arm)*110.-17.9*reel_speed)*dt
        arm+=clampf(reel_speed,-184,179)*dt
        tension=clampf((g*.124+maxf(0,arm-rest)*.008)*smoothstep(0.,.092,contact),0.,1.)
        storing=maxf(storing,tension)
        yaw_speed=direction*speed*units/arm
        radial=radial.rotated(yaw_speed*dt)
        position=anchor+radial*arm
        heading=Vector2.UP.angle_to(radial.rotated(direction*PI/2))
    else:
        var residual=recovery*(1-exp(-dt*22))
        recovery-=residual
        heading+=residual
        free_time+=dt
        # A critical spring prevents a steering reversal from moving the body sideways instantly.
        var frequency=17.5 if absf(steer_goal)>.001 else 21.
        steer_rate+=((steer_goal-steer_angle)*frequency*frequency-2.*frequency*steer_rate)*dt
        steer_angle+=steer_rate*dt
        yaw_speed=0.
        position+=Vector2.UP.rotated(heading+steer_angle)*speed*units*dt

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
    var traction_balance=(wheels[0]+wheels[1]-wheels[2]-wheels[3])*.5
    var lock=smoothstep(.45,4.2,absf(lateral_g)) if direction!=0. else 0.
    var drive=clampf(.028+.27*lock+.105*grip_loss+.005*maxf(0,acceleration),0.,.48)
    spin_ratio=lerpf(spin_ratio,drive,1-exp(-dt*(14 if direction!=0 else 19)))
    var ramp=smoothstep(.018,.285,contact)
    var beta=direction*(.31+.249*lock+(1.-grip)*.73+.112*grip_loss+.067*traction_balance)*ramp
    # An excessively late high-load release can lose the rear completely.
    if direction!=0:beta+=direction*oversteer*.52
    var course=heading+steer_angle
    var omega=11.2 if direction!=0 else 4.12/slide_time
    if direction==0.:omega=lerpf(omega,13.8,smoothstep(.10,.52,free_time))
    var damping=(.895 if direction!=0 else .92)*omega*2.
    var feed=yaw_speed*windup+.67*steer_rate
    var moment=omega*omega*wrapf(course+beta-body_yaw,-PI,PI)+damping*(feed-body_rate)
    # Finite angular acceleration and progressive torque reduce the whip on entry and release.
    yaw_accel=lerpf(yaw_accel,clampf(moment,-55.,55.),1.-exp(-dt*48.))
    body_rate=clampf(body_rate+yaw_accel*dt,-5.75,5.75)
    body_yaw+=body_rate*dt
    previous_drift=drift
    drift=wrapf(body_yaw-course,-PI,PI)
    breakaway=absf(drift)>deg_to_rad(60.)
    var u=maxf(.7,speed*cos(drift))
    var v=-speed*sin(drift)
    rear_slip=atan2(BACK*body_rate-v,u)
    var front_flow=atan2(v+FRONT*body_rate,u)
    var steering=clampf(front_flow*.94-.205*drift,-.455,.455)
    if direction==0.:steering=clampf(steering+.65*steer_angle+.07*steer_rate,-.455,.455)
    rack=move_toward(rack,steering,minf(5.8,17.*absf(steering-rack))*dt)
    _contacts(dt)

func duplicate_sim():
    var copy=get_script().new()
    copy.configure(level)
    for k in ["position","heading","speed","drift","rear_slip","longitudinal","yaw_speed","anchor","arm","rest","direction","body_yaw","body_rate","rack","reel_speed","load_side","spring","spring_rate","spin_ratio","grip_loss","exit_kick","yaw_accel","tire_drag","load_drag","slip_power","free_time","steer_goal","steer_angle","steer_rate","slide_time","contact","storing","tension"]:
        copy.set(k,get(k))
    copy.wheels=wheels.duplicate()
    copy.scrub=scrub.duplicate()
    return copy
