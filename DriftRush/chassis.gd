extends RefCounted

# Cosmetic state only. The timing predictor, physics and hit tests all use
# dynamics.gd and never read suspension, camera or vibration state.
var pitch := 0.0
var pitch_velocity := 0.0
var brake := 0.0
var grip_hit := 0.0
var rim_hit := 0.0
var road_noise := 0.0
var camera_lag := 0.0
var shift_kick := 0.0
var lean := Vector2.ZERO
var offset := Vector2.ZERO
var release_after := 0.0
var pulse_after := 0.0
var buzz_lock := 0.0
var shoulder := false
var travel_m := 0.0
var tap_side := 0.0

func advance(dt:float,sim,edge:float,rpm:float,clock:float,shift:float):
    var velocity=smoothstep(3.,41.,sim.speed)
    travel_m+=dt*sim.speed
    var kerb=smoothstep(83.,121.,edge)
    # Road frequency depends on distance, so it stops when the car stops.
    var bumps=sin(travel_m*1.14)+.49*sin(travel_m*2.08+.36)
    road_noise=velocity*(bumps*(.19+kerb*.64)+.1*sin(clock*71.)*rpm)
    var scrub=sin(travel_m*1.72)+.53*sin(travel_m*2.35+.9)
    road_noise+=scrub*.315*sim.load_drag*smoothstep(2.,16.,sim.speed)
    # Follow the same axle load that controls corner entry and grip.
    var target=clampf(14.8*sim.front_transfer+.34*sim.load_drag,-2.8,3.8)
    var lag=clampf(sim.longitudinal*1.95,-10.,30.)
    camera_lag=lerpf(camera_lag,lag,1.-exp(-dt*(6.4 if lag>camera_lag else 4.5)))
    # Phase relative to clutch engagement, so a shift has the same first
    # impulse at 30, 60 and 120 fps, regardless of the scene clock.
    shift_kick=shift*shift*sin((1.-shift)*TAU*1.75)
    pitch_velocity+=((target-pitch)*172.-16.*pitch_velocity)*dt
    pitch+=pitch_velocity*dt
    grip_hit=move_toward(grip_hit,0.,dt*5.7)
    rim_hit=move_toward(rim_hit,0.,dt*6.8)
    brake=lerpf(brake,smoothstep(1.4,8.,-sim.longitudinal),1.-exp(-dt*21.))
    var rebound=sin(grip_hit*TAU)*grip_hit
    offset=Vector2(-sim.roll*1.49+tap_side*rebound*1.85,pitch+road_noise+shift_kick*1.38)
    lean=Vector2(-sim.roll*.046,pitch*.023)
    buzz_lock=maxf(0.,buzz_lock-dt)
    pulse_after=maxf(0.,pulse_after-dt)

func load_at(sim,side:float,rear:bool)->float:
    var i=(2 if rear else 0)+(1 if side>0. else 0)
    return sim.loads[i]
