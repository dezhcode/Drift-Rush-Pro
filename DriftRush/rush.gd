extends Node2D
# All gameplay distances use the same coordinate system as the Blender road.
enum Mode { READY, RUN, PAUSE, CRASH, RESULT, WIN, MAP }
const WIDTH := 960.0
const LOW_BEAM = preload("res://art/low_beam.png")
const CAR_SIZE := Vector2(129.,223.)
const PLATE_SIZE := Vector2(288.,498.)
# Projected centres of the two optical elements on the right, from vehicle.py.
# Pixel positions relative to the centre of the Blender plate. Mirror on the left.
const INNER_PROJECTOR := Vector2(64.481604,-196.906948) * CAR_SIZE / PLATE_SIZE
const OUTER_PROJECTOR := Vector2(75.522170,-183.120604) * CAR_SIZE / PLATE_SIZE


const Chassis = preload("res://chassis.gd")
const DAPPLE = preload("res://art/dapple.png")
const SURFACE = preload("res://art/body_surface.png")
const TREAD = preload("res://art/tread.png")
const SHADOW_ATLAS=preload("res://art/occlusion.png")
const SHADOW_SIZE=Vector2(264.,330.)
const SUN_VECTOR = [Vector2(49,31),Vector2(23,20),Vector2(-57,29),Vector2(9,8)]
const SUN_GAIN = [.85,1.,.86,.13]
const HAPTICS = ["Off","Soft","Normal","Strong"]
var ride=Chassis.new()
var haptics=2
var current_plate=0
var lamp_origin=0.
const CAR := preload("res://art/coupe.png")
const HUB := [preload("res://art/hub0.png"),preload("res://art/hub1.png")]
const SCORE_FONT := preload("res://type/Score.ttf")
const DISPLAY := preload("res://type/BarlowCondensed-BoldItalic.ttf")
const BODY := preload("res://type/Inter-Bold.ttf")
const INK := Color("11151dea")
const GOLD := Color("ffcd13")
const MINT := Color("66fcff")
const SAVE := "user://valley.cfg"
var terrain: Array[Texture2D] = []
var road := PackedVector2Array()
var cursor=preload("res://route_cursor.gd").new()
var crossings=[]
var under_deck=0.
var preview_offset=Vector2.ZERO
var follow_target=Vector2.ZERO
var bridge_signs=[]
var cue_locked=false
var turns: Array = []

var sounds := {}
var glow: GradientTexture2D
var phase := Mode.READY
var shape := Vector2(960,1706)
var safe := 0.0
var bottom := 0.0
var hooked := false
var muted := false

var score := 0

var bars := 0
var velocity := 0.0
var facing := 0.0
var car := Vector2.ZERO
var view := Vector2.ZERO
var timer := 0.0
var age := 0.0
var shake := 0.0
var nitro := 0.0
var release_fade := 0.0
var crash_reason := ""
var marks := []
var smoke := []
var sparks := []
var last_mark := Vector2.ZERO
var track_span := Vector2.ZERO
var config := ConfigFile.new()
var turn: Dictionary
var begin: float
var apex: float
var end: float
var hub: Vector2
var side: float
var can_save := true

var tiles=[]
const MIST=preload("res://art/mist.png")
var motion=Vector2.ZERO
var mist_layers=[]
var boost_sprite:Sprite2D

func _layer(tex:Texture2D,shader:Shader,z:int):
    var spr=Sprite2D.new()
    spr.texture=tex
    var mat=ShaderMaterial.new()
    mat.shader=shader
    spr.material=mat
    spr.z_index=z
    add_child(spr)
    return spr

func _lighting_setup():
    var coat=ShaderMaterial.new()
    coat.shader=preload("res://paint.gdshader")
    material=coat
    material.set_shader_parameter("surface_map",SURFACE)
    material.set_shader_parameter("shade_map",DAPPLE)
    boost_sprite=_layer(glow,preload("res://bloom.gdshader"),-2)
    for i in 3:
        var fog=_layer(MIST,preload("res://mist.gdshader"),-1)
        fog.scale=Vector2.ONE*1500/MIST.get_size()
        mist_layers.append(fog)

func _light_pose():
    boost_sprite.visible=nitro>.02 and phase==Mode.RUN
    if boost_sprite.visible:
        boost_sprite.position=frame_tf*(car+view+shake_xy+Vector2.DOWN.rotated(facing)*155)
        boost_sprite.rotation=facing+bank
        boost_sprite.scale=Vector2(198,310)*zoom_level/boost_sprite.texture.get_size()
        boost_sprite.material.set_shader_parameter("throttle",nitro)
        boost_sprite.material.set_shader_parameter("clock",timer)
    var section=clampi(floori(-car.y/TILE),0,terrain.size()-1)
    var y=-car.y-section*TILE
    var high=STAGES[stage][section] in [2,4,6,7,8,9]
    var amount=smoothstep(0,680,y)*(1-smoothstep(TILE-740,TILE,y))*(1-tunnel)
    for i in mist_layers.size():
        var fog=mist_layers[i]
        fog.visible=quality>0 and i<=quality and high and amount>.01
        if fog.visible:
            fog.position=Vector2(70+815*(i%2)+78*sin(timer*.23+i),fposmod(view.y*.48+timer*7+i*(shape.y+1510)/3,shape.y+1510)-755)
            fog.material.set_shader_parameter("density",amount*.34)

var zoom_level=1.0
var frame_tf=Transform2D.IDENTITY
var shake_xy=Vector2.ZERO
var tunnel=0.0
var gear=1
var shift_time=0.0
var points=0
var chain=0
var turn_peak=0.0
var turn_edge=0.0
var reward=0
var best=[]
var gain_label=""
const LOOPS=["idle","motor","power","air","spool","bass","growl","mid","top","whine","birds","stand","hill","rub","slide","scream","rub_r","slide_r","scream_r"]
const FX=["blip","lunge","crack","upcut","shift","valve","rev","latch","boost","impact","ping","passby","bite","pop","blast"]
var aux_buses=[]
var fly_pan:AudioEffectPanner
var flare=0.
var pop_delay=0.
var slip_memory=0.
var rail_lock=0.
var brake_heat=0.
var engine_thump=0.
func _pan_bus(pan:float,label:String):
    var idx=AudioServer.bus_count
    AudioServer.add_bus()
    AudioServer.set_bus_name(idx,label)
    AudioServer.set_bus_send(idx,AudioServer.get_bus_name(track_bus))
    var effect=AudioEffectPanner.new()
    effect.pan=pan
    AudioServer.add_bus_effect(idx,effect)
    aux_buses.push_front(idx)
    return effect

func _mix(key:String,amount:float,pitch:float,dt:float):
    var a=sounds[key]
    var vol=0. if muted or phase in [Mode.CRASH,Mode.RESULT,Mode.WIN] else amount
    a.volume_linear=lerpf(a.volume_linear,vol,1.-exp(-dt*31.))
    a.pitch_scale=clampf(pitch,.32,2.16)

func _buzz(ms:int,amp:float,priority:=false):
    if haptics==0 or (ride.buzz_lock>0. and not priority):return
    ride.buzz_lock=.052 if priority else .078
    # Duration still distinguishes the levels on hardware without amplitude control.
    var strength=[0.,.54,1.,1.26][haptics]
    var duration=roundi(ms*[0.,.78,1.,1.16][haptics])
    if OS.has_feature("android"):
        Input.vibrate_handheld(duration,clampf(amp*strength,.02,1.))

func _feedback(dt:float):
    ride.advance(dt,sim,near_edge,rpm,timer,engine_thump)
    if ride.release_after>0.:
        ride.release_after-=dt
        if ride.release_after<=0.:_buzz(14,.46,true)
    if near_edge>96. and not ride.shoulder:
        ride.shoulder=true
        ride.rim_hit=1.
        if not cue:_buzz(16,.49)
    elif near_edge<75.:ride.shoulder=false
    if hooked and not cue and sim.contact>.105 and (not cue_locked or release_at-sim.contact>.095) and ride.pulse_after<=0.:
        var pull=clampf(.66*sim.tension+.34*sim.slip_power,0.,1.)
        if pull>.22:
            _buzz(roundi(6.+8.*pull),.1+.25*pull)
            ride.pulse_after=lerpf(.24,.115,pull)

# A separate tachometer and driveline model. No changes to tire or winch forces.
const REDLINE=8100.
const GEARS=[0.,11.95,21.,32.4,44.1,56.3,68.8]
var gear_age=0.
var shift_start=0.
var throttle=0.
var coast=0.
var flare_rpm=0.
var intake=0.
var kick_age=0.
var was_taut=false
var releases=0
var limiter=0.
var load_rise=0.
var coupling=0.
var last_pulse=0.

func _reset_motor():
    shift_up=false
    gear_age=0.
    shift_start=0.
    throttle=0.
    coast=0.
    flare_rpm=0.
    intake=0.
    kick_age=0.
    was_taut=false
    releases=0
    limiter=0.
    last_pulse=0.
    coupling=0.
    load_rise=0.

func _drivetrain(dt:float,active:bool,speed:float,ratio:float,spin:float,scrub:float,pull:float):
    gear_age+=dt
    kick_age+=dt
    last_pulse+=dt
    shift_time=maxf(0,shift_time-dt)
    down_blip=move_toward(down_blip,0,dt*4.8)
    flare=move_toward(flare,0.,dt*7.8)
    engine_thump=move_toward(engine_thump,0.,dt*6.)
    rail_lock=maxf(0,rail_lock-dt)
    if pop_delay>0.:
        pop_delay-=dt
        if pop_delay<=0. and active:
            flare=1.
            _play("pop",-12.7,.88+.047*gear)
    var slowing=smoothstep(1.,10.,-sim.longitudinal)
    var straight=active and not hooked
    var pushing=straight and (sim.acceleration>1. or exit_push>.1 or nitro>.1)
    var locked=active and hooked
    if locked and not was_taut:
        # A brief exhaust burble as the cable comes under load.
        if gear_age>.21 and speed>11.:
            _play("pop",-16.3,.89+.036*gear)
            flare=.48
    if was_taut and straight:
        releases+=1
        kick_age=0.
        flare_rpm=545.+415.*scrub+320.*nitro
        if last_pulse>.48:
            _play("lunge",-10.-1.7*(releases%3),.81+.27*ratio+.06*(releases%3))
            last_pulse=0.
    was_taut=locked
    var old=gear
    var cruising=coast>.72 and gear_age>.61 and speed>GEARS[gear]*.761 and _remaining()>speed*sim.units*.49
    if active and shift_time<=0. and gear_age>.29:
        if gear<6 and (speed>GEARS[gear] or cruising) and straight:gear+=1
        elif gear>1 and speed<GEARS[gear-1]*(.953 if locked else (.706 if not pushing else .863)):gear-=1
        if gear!=old:
            shift_up=gear>old
            gear_age=0.
            shift_start=rpm*REDLINE
            shift_time=.202 if shift_up else .215
            engine_thump=1.
            if not cue:_buzz(9,.23)
            _play("shift",-12.6 if shift_up else -15.,.94+.089*gear)
            if shift_up:
                if not cruising:_play("upcut",-10.-gear*.82,.78+.1*gear)
                _play("valve",-25.5 if cruising else -21.,1.09+.03*gear)
                if not cruising and (old%2==0 or nitro>.1):
                    _play("crack",-15.,1.12+.05*gear)
                pop_delay=.069 if not cruising else 0.
            else:
                down_blip=1.
                if speed>12. and not cruising:flare=maxf(flare,.72)
                _play("blip",-6.8,1.34+.055*gear)
    # An ignition cut precedes the clutch bite, followed by a short torque surge.
    var cut=(1.-smoothstep(.066,.158,gear_age)) if shift_up else 0.
    var bite=smoothstep(.081,.149,gear_age)*(1.-smoothstep(.16,.34,gear_age)) if shift_up else 0.
    coast=move_toward(coast,1. if straight and not pushing else 0.,dt*(1.7 if straight and not pushing else 7.8))
    var falling=slowing*(1.-smoothstep(.11,.42,sim.contact)) if locked else 0.
    var gas=0.
    if active:
        if locked:gas=clampf(.47+.35*scrub+.19*sim.tension-.83*falling,.07,1.)
        else:gas=clampf(.82+.18*pull-.376*coast+.16*exit_push+.25*nitro,0.,1.)
    # The physics throttle is integrated during cue prediction too. Sound can
    # follow that state and add ignition cuts without affecting the race line.
    var pressure=smoothstep(.72,1.02,speed/sim.limit)*smoothstep(.15,.86,ratio)
    if active:
        gas=lerpf(gas,maxf(sim.drive_input,gas*.72),.43)
        if straight:gas=clampf(gas+.34*pressure,0.,1.)
    var prior=throttle
    throttle=lerpf(throttle,gas,1.-exp(-dt*(14. if gas>throttle else 23.)))
    load_rise=lerpf(load_rise,clampf((throttle-prior)/dt*.29,0.,1.),1.-exp(-dt*18.))
    motor_load=throttle*(1.-.94*cut)
    intake=lerpf(intake,motor_load,1.-exp(-dt*8.))
    flare_rpm*=exp(-dt*5.7)
    coupling=lerpf(coupling,spin,1.-exp(-dt*12.))
    var ratio_gear=clampf(speed/GEARS[gear],0.,1.054)
    var crank=ratio_gear*7480.
    # The clutch partially couples the motor to the faster rear axle.
    # Wheelspin can raise the revs without forcing a premature upshift.
    var axle_speed=(sim.wheel_omega[2]+sim.wheel_omega[3])*.5*sim.WHEEL_RADIUS
    var rpm_slip=clampf((axle_speed-speed)/GEARS[gear],-.06,.34)*7480.
    crank+=rpm_slip*(.32+.24*motor_load)*(1.-cut)
    if gear==1 and active:
        crank=maxf(crank,1520.+smoothstep(0.,.24,age)*1910.+480.*pull)
    var revs=crank+coupling*845.+throttle*352.+flare_rpm+nitro*224.-coast*470.
    if locked:
        var slip_surge=smoothstep(.09,.355,sim.contact)*(1.-smoothstep(.38,.89,sim.contact))
        revs+=sim.tension*138.-falling*1380.+slip_surge*592.-smoothstep(.45,1.2,sim.contact)*297.
    if down_blip>0.:revs+=sin(PI*down_blip)*995.
    if shift_time>0.:
        var engagement=smoothstep(.015,.123 if shift_up else .097,gear_age)
        revs=lerpf(shift_start,revs,engagement)-316.*sin(PI*engagement)
    # Slight mechanical irregularity and load flutter at steady speed.
    revs+=(sin(timer*11.2)+.48*sin(timer*19.7)+.31*sin(4.7*timer))*lerpf(31.,66.,coast)
    if shift_up:
        revs-=smoothstep(.041,.125,gear_age)*(1.-smoothstep(.136,.41,gear_age))*lerpf(717.,1085.,ratio)
    revs+=bite*84.
    if not active:revs=965.+38.*sin(timer*4.4)
    limiter=smoothstep(7980.,8470.,revs)*maxf(0.,sin(timer*58.))
    var tacho=clampf(revs-385.*limiter,870.,REDLINE)/REDLINE
    rpm=lerpf(rpm,tacho,1.-exp(-dt*(32. if shift_time>0. else 13.8)))
    var hz=rpm*REDLINE/32.8
    var running=smoothstep(.132,.254,rpm)
    var drive=running*(1.-.90*cut)*(1.-.42*limiter)
    var hit=(1.-smoothstep(.015,.27,kick_age)) if releases>0 else 0.
    var energy=drive*(.264+.36*throttle+.076*coast+.065*bite+.067*hit+.06*load_rise)
    var lo=1.-smoothstep(.29,.54,rpm)
    var hi=smoothstep(.61,.898,rpm)
    var main=1.-lo-hi
    var snarl=.24+.72*intake+.18*nitro
    var roar=drive*pressure*(.56+.44*intake)
    var gust=1.+.055*sin(timer*4.2)+.04*sin(timer*7.9+1.6)
    var wind=(.085*ratio+.185*ratio*ratio+.048*pressure+.09*nitro)*gust
    wind*=1.-.37*maxf(tunnel,under_deck)
    _mix("idle",.235*(1.-running),.72+.25*rpm,dt)
    _mix("bass",energy*sqrt(lo),hz/102.,dt)
    # Independent octave under the high-speed engine. Wind can continue
    # through a shift while this layer follows the ignition cut.
    _mix("growl",.242*roar,hz/204.,dt)
    _mix("mid",energy*(.885*sqrt(main)+.235*hi+.19*lo),hz/144.,dt)
    _mix("top",energy*.87*sqrt(hi)*snarl,hz/236.,dt)
    _mix("motor",drive*(.255+.286*throttle+.067*coast+.122*bite),hz/122.,dt)
    _mix("power",drive*(.083+.122*pressure+.21*throttle+.097*exit_push+.072*load_rise)*smoothstep(.29,.69,rpm),hz/214.,dt)
    _mix("air",wind,.57+.79*ratio+.17*nitro,dt)
    _mix("spool",(.078+.12*nitro)*motor_load*smoothstep(.24,.93,rpm),.41+.95*rpm+.27*nitro,dt)
    _mix("whine",.029*drive*(.4+ratio),.4+.91*rpm,dt)


func _audio(dt):
    var active=phase==Mode.RUN
    var speed=sim.speed if active else 0.
    var ratio=clampf(speed/50.,0.,1.18)
    var spin=sim.spin_ratio if active else 0.
    var scrub=sim.slip_power if active else 0.
    var pull=clampf(sim.longitudinal/10.,0,1) if active else 0.
    var section=clampi(floori(-car.y/TILE),0,terrain.size()-1)
    var biome=STAGES[stage][section]
    var local_y=-car.y-section*TILE
    var mountain=biome in [2,4,6,7,8,9]
    var straight=local_y>modules[biome].turns[-1].end+220
    var crowd=maxf(1.-smoothstep(230.,970.,local_y),smoothstep(TILE-970,TILE-270,local_y))
    if straight and biome in [0,2,4,7,8,9]:crowd=maxf(crowd,.65)
    _drivetrain(dt,active,speed,ratio,spin,scrub,pull)
    var degrees=absf(rad_to_deg(sim.drift)) if active else 0.
    for i in 2:
        var suffix="" if i==0 else "_r"
        var shear=smoothstep(1.7,9.,sim.slide_speed[i+2]) if active else 0.
        var grip=sim.scrub[i+2]*shear*(.74+.14*sim.loads[i+2])
        var pitch=.81+.13*ratio+.0029*degrees+.018*i-.047*sim.load_drag+.084*minf(1.,absf(sim.wheel_slip[i+2]))
        _mix("rub"+suffix,grip*(.169-.101*smoothstep(18,35,degrees)+.095*sim.load_drag),pitch-.048*sim.load_drag,dt)
        _mix("slide"+suffix,(.202+.027*sim.load_drag)*grip*smoothstep(14,31,degrees),pitch,dt)
        _mix("scream"+suffix,.113*grip*smoothstep(32,55,degrees),pitch+.03,dt)
    if active:
        if slip_memory>=13. and degrees<13. and not hooked:
            _play("bite",-15,.84+.26*ratio)
            ride.grip_hit=1.
            ride.tap_side=last_side
            _buzz(13,.31)
        if slip_memory<46. and degrees>=46.:_buzz(23,.33)
        if speed>14 and rail_lock<=0 and (near_edge>77. or (straight and local_y<TILE-505)):
            rail_lock=.71
            fly_pan.pan=clampf(-sim.load_side*.25,-.75,.75) if hooked else (.72 if int(local_y/100.)%2 else -.72)
            _play("passby",-20.+ratio*7.,.82+.52*ratio)
    slip_memory=degrees
    var ambient=(1.-.78*ratio)*(1.-.9*tunnel)
    _mix("stand",.133*crowd*ambient,1.,dt)
    _mix("birds",(.038 if active else .077)*ambient*(.24 if mountain else 1.)*(1.-.48*crowd),1.+.02*biome,dt)
    _mix("hill",.064*ambient*(1. if mountain else .36),.83+.29*ratio,dt)
    var reflections=maxf(maxf(tunnel,under_deck*.8),.296 if mountain else 0.) if active and not muted else 0.
    echo.tap1_level_db=linear_to_db(maxf(.0003,reflections*.38))
    echo.tap2_level_db=linear_to_db(maxf(.0003,reflections*.23))
    var load=clampf(-sim.longitudinal*.061+.28*scrub,0.,1.) if active else 0.
    brake_heat=move_toward(brake_heat,load,dt*(1.5 if brake_heat<load else .29))

const QUALITY=["Low","High","Ultra"]
const LIGHT=["Dawn","Day","Sunset","Night"]
const SKY=[1,0,1,2,0,2,1,3,1,2,0,3,2,1,3,2,0,1,0,2,1,3,0,3]
var quality=1
var high_rate=false
var options=false
var daylight=1
var sky_tint=Color.WHITE
var section_tex=-1
var particles=[]
var chips=[]
var last_leaf=-1.
var crash_v=Vector2.ZERO
var line_shift=0.
var leaf_rng=RandomNumberGenerator.new()
var base_rate=60
var kick=0.
func _quality():
    base_rate=30 if quality==0 else (120 if quality==2 and high_rate else 60)
    Engine.max_fps=base_rate
    Engine.physics_ticks_per_second=120 if base_rate==120 else 60
    for t in tiles:t.material.set_shader_parameter("detail",quality)
    material.set_shader_parameter("detail",quality)
    queue_redraw()

func _options_touch(p:Vector2,y:float):
    if absf(p.x-480)>354:return
    for i in 3:
        if absf(y-(-245+133*i))<58:
            quality=i
            _quality()
    if absf(y-177)<53 and quality==2:
        high_rate=not high_rate
        _quality()
    if absf(y-300)<55 and p.x>488:
        haptics=(haptics+1)%HAPTICS.size()
        _buzz(23,.55,true)
    elif absf(y-300)<55:
        muted=not muted
        if muted:
            for s in sounds.values():s.volume_db=-75
    if absf(y-448)<60:options=false
    _persist()
    queue_redraw()

func _options_panel():
    var m=shape.y*.5
    draw_rect(Rect2(Vector2.ZERO,shape),Color(.018,.039,.062,.78))
    _pill(Rect2(88,m-514,784,1054),50,Color("0e1d2b"))
    _stripes(146,m-414,41,GOLD)
    _title("Race setup",423,m-413,72,463)
    _caption(SCORE_FONT,"0.15.0",767,m-411,31,88,MINT)
    _caption(BODY,"Graphics",239,m-344,24,192,Color("aac1d3"))
    _caption(BODY,"FPS target",708,m-344,24,218,Color("aac1d3"))
    for i in 3:
        var y=m-245+i*133
        var c=quality==i
        _pill(Rect2(135,y-56,690,112),27,GOLD if c else Color("213545"))
        var col=Color("101d26") if c else Color.WHITE
        for j in 3:draw_rect(Rect2(168+16*j,y+20-j*13-14,11,14+j*13),col if j<=i else Color("496276"))
        _title(QUALITY[i],320,y-14,43,168,col)
        _caption(BODY,["Light effects","Balanced effects","Full effects"][i],367,y+24,22,255,col if c else Color("b8cddc"))
        _caption(SCORE_FONT,str([30,60,120 if high_rate else 60][i]),712,y,44,146,col)
    var fast=quality==2 and high_rate
    _pill(Rect2(135,m+126,690,102),26,Color("1a3042") if quality==2 else Color("132633"))
    _title("120 Hz  /  Ultra",336,m+177,38,370,Color.WHITE if quality==2 else Color("8a9eac"))
    _pill(Rect2(682,m+152,104,50),25,MINT if fast else Color("425363"))
    draw_circle(Vector2(759 if fast else 709,m+177),19,INK if fast else Color("d1dce3"))
    _pill(Rect2(135,m+249,339,102),26,Color("1a3042"))
    _title("Sound",249,m+300,38,180)
    _pill(Rect2(340,m+275,104,50),25,MINT if not muted else Color("425363"))
    draw_circle(Vector2(417 if not muted else 367,m+300),19,INK if not muted else Color("d1dce3"))
    _pill(Rect2(488,m+249,337,102),26,Color("1a3042"))
    _title("Haptics",603,m+300,35,168)
    _caption(BODY,HAPTICS[haptics],746,m+300,25,128,MINT if haptics else Color("99acbe"))
    _pill(Rect2(265,m+393,430,110),42,GOLD)
    _title("Done",480,m+448,50,262,INK)

func _settings_key(p:Vector2):
    _pill(Rect2(p.x-104,p.y-43,208,86),38,Color("0b131ff4"))
    for j in 3:
        var xy=p+Vector2(-55,-15+15*j)
        _beam(xy-Vector2(19,0),xy+Vector2(19,0),4.,Color.WHITE)
        draw_circle(xy+Vector2(8 if j==1 else -7,0),6,GOLD)
    _title(QUALITY[quality],p.x+31,p.y,36,113,Color.WHITE)

# Rotation in car space compensates for body yaw, keeping the sun fixed on the track.
# Red and green hold two solar elevations. Blue holds diffuse occlusion.
func _shadow_frames(yaw:float,period:int)->Vector4:
    var index=fposmod(SUN_VECTOR[period].angle()-yaw,TAU)*(32./TAU)
    var first=floori(index)%32
    var elevation=[.84,0.,1.,0.][period]
    return Vector4(first,(first+1)%32,index-floorf(index),elevation)

func _atmosphere(section:int):
    if section_tex!=section:
        section_tex=section
        material.set_shader_parameter("valley",terrain[section])
    var biome=STAGES[stage][section]
    var mod=modules[biome]
    var lit=fposmod(facing,TAU)*32./TAU
    current_plate=posmod(floori(lit),32)
    material.set_shader_parameter("next_plate",lighting[(current_plate+1)%32])
    material.set_shader_parameter("blend_plate",lit-floorf(lit))
    material.set_shader_parameter("car_pos",car+ride.offset.rotated(facing))
    material.set_shader_parameter("body_lean",ride.lean)
    material.set_shader_parameter("lamp_origin",lamp_origin)
    material.set_shader_parameter("brake",ride.brake)
    material.set_shader_parameter("running_lights",_lamp_level())
    material.set_shader_parameter("shadow_frames",_shadow_frames(facing,daylight))
    material.set_shader_parameter("trees",_tree_density(biome))
    material.set_shader_parameter("sun_gain",SUN_GAIN[daylight])
    var uv=Vector2((car.x-mod.center+MAP_WIDTH*.5)/MAP_WIDTH,1.-(-car.y-section*TILE)/TILE)
    material.set_shader_parameter("site",uv)
    material.set_shader_parameter("deck_origin",Vector2(mod.center-MAP_WIDTH*.5,-(section+1)*TILE))
    material.set_shader_parameter("bearing",Vector2(cos(facing),sin(facing)))
    material.set_shader_parameter("light",sky_tint)
    material.set_shader_parameter("roof",maxf(tunnel,.76*under_deck))
    material.set_shader_parameter("clock",timer)
    for t in tiles:
        if not t.visible:continue
        t.material.set_shader_parameter("clock",timer)
        t.material.set_shader_parameter("boost",nitro)
        t.material.set_shader_parameter("backfire",maxf(flare,.28*motor_load))
        t.material.set_shader_parameter("car_at",frame_tf*(car+view+shake_xy))
        t.material.set_shader_parameter("tail",Vector2.DOWN.rotated(facing+bank))
func _outdoor(dt):
    var distance=cursor.distance
    if distance>last_leaf+68. and quality>0:
        last_leaf=distance
        var k=cursor.lengths.bsearch(distance+1380.)
        if k<road.size()-1:
            var d=(road[k+1]-road[k]).normalized()
            var section=clampi(int(-road[k].y/TILE),0,terrain.size()-1)
            var kind=STAGES[stage][section]
            if kind!=6 and fposmod(-road[k].y,TILE)<modules[kind].turns[-1].end:
                var n=3 if kind in [3,5,9] else 1
                for j in n:
                    particles.append([road[k]+d.orthogonal()*leaf_rng.randf_range(-139,139)+d*j*26.,Vector2.ZERO,leaf_rng.randf_range(0,6.28),0.,leaf_rng.randf_range(.66,1.28)])
    for i in range(particles.size()-1,-1,-1):
        var a=particles[i]
        var dif=a[0]-car
        if a[3]==0. and dif.length_squared()<18769.:
            var side=Vector2.RIGHT.rotated(sim.heading)
            a[1]=side*signf(side.dot(dif))*(132+sim.speed*5)+Vector2.DOWN.rotated(sim.heading)*108
            a[3]=.001
        if a[3]>0:
            a[3]+=dt
            a[0]+=a[1]*dt
            a[1]*=exp(-dt*1.75)
            a[2]+=dt*a[4]*11.
        if dif.y>950. or a[3]>1.29:particles.remove_at(i)
    for i in range(chips.size()-1,-1,-1):
        var p=chips[i]
        p[2]+=dt
        p[0]+=p[1]*dt
        p[1]*=exp(-dt*4)
        if p[2]>.54:chips.remove_at(i)
    if quality>0 and absf(sim.drift)>.57 and chips.size()<52 and randf()<dt*(40. if quality==1 else 75.):
        var sign_x=-1 if randf()>.5 else 1
        chips.append([car+Vector2(sign_x*39.,56.).rotated(facing),Vector2(sign_x*randf_range(45,226),randf_range(98,280)).rotated(facing),0.])

func _foliage(origin:Vector2):
    _at(origin)
    for a in particles:
        var z=sin(minf(a[3],.72)*PI/.72)*36
        var p=a[0]-Vector2(0,z)
        var tip=Vector2.RIGHT.rotated(a[2])*9*a[4]
        var normal=tip.orthogonal()*.43
        _beam(a[0]-tip*.6,a[0]+tip*.6,5.,Color(0,0,0,.35))
        var c=Color("e48d32") if a[4]>.89 else Color("bbca43")
        c.a=1.-smoothstep(.87,1.27,a[3])
        draw_colored_polygon(PackedVector2Array([p-tip,p-normal,p+tip,p+normal]),c)
    for a in chips:
        var v=a[0]-Vector2(0,13.*absf(sin(a[2]*12.)))
        _beam(v,v+Vector2(5,2).rotated(a[2]*20),3,Color(.05,.037,.034,1.-a[2]*1.85))

func _track_life(origin:Vector2):
    _at(origin)
    var first=clampi(floori((-car.y-1400)/TILE),0,terrain.size()-1)
    var last=clampi(floori((-car.y+2280)/TILE),first,terrain.size()-1)
    for i in range(first,last+1):
        var base=i*TILE
        var kind=STAGES[stage][i]
        if kind==6:
            for j in 26:
                var pt=Vector2(660,-base-515-71*j)
                if pt.y+origin.y< -115 or pt.y+origin.y>shape.y+110:continue
                _beam(pt,pt+Vector2(0,-73),17,Color("25303b"))
                _beam(pt-Vector2(3,0),pt-Vector2(3,73),8,Color("9eaab2"))
                _beam(pt-Vector2(5,0),pt-Vector2(5,72),2,Color("edf6ff"))
                draw_rect(Rect2(pt-Vector2(10,9),Vector2(20,13)),GOLD if j%2==0 else Color("ed3e23"))
    _at(origin)
    if daylight==3:
        for j in range(maxi(0,score-1),mini(score+3,turns.size())):
            var t=turns[j]
            for side_x in [-1,1]:
                var p=Vector2(t.sx,-t.start)+Vector2(175*side_x,0).rotated(t.inc)
                _soft(p,Vector2(519,515),Color(.41,.72,1.,.27))
                _soft(p,Vector2(86,86),Color(.34,.84,1.,.92))
                draw_circle(p,8,Color("dcfcff"))

# Dawn, sun, autumn sunset and night. Blend smoothly across tunnel portals.
func _lamp_level()->float:
    var ambient=[.50,0.,.66,1.][daylight]
    return lerpf(ambient,1.,smoothstep(.0,.83,tunnel))

# Beam bottom centre, visible projector and bumper all share the same rigid
# shell transform, including pitch offset, roll, zoom and screen shake.
func _projector(side:float,outer:bool)->Vector2:
    var lens=OUTER_PROJECTOR if outer else INNER_PROJECTOR
    return Vector2(side*lens.x,lens.y)

func _beam_rect(lens:Vector2,width:float,reach:float)->Rect2:
    return Rect2(lens.x-width*.5,lens.y-reach,width,reach)

func _lamp_spill():
    var dark=_lamp_level()
    if dark<.005 and ride.brake<.018:return
    var reach=(256.+107.*dark)*(1.-.016*ride.pitch)
    var red=.30*dark+(.32+.30*dark)*ride.brake
    for s in [-1,1]:
        if dark>.005:
            var inner=_projector(s,false)
            var outer=_projector(s,true)
            draw_texture_rect(LOW_BEAM,_beam_rect(inner,184.,reach),false,Color(1.,1.,1.,.47*dark))
            draw_texture_rect(LOW_BEAM,_beam_rect(outer,133.,reach*.51),false,Color(.92,.97,1.,.24*dark))
        _soft(Vector2(s*26.,113),Vector2(74,114),Color(1.,.035,.012,red*.76))
        if quality>0:
            _soft(Vector2(s*25.,109),Vector2(32,86),Color(1.,.115,.035,red*.58))

# Bright cores are confined to the actual LEDs in paint.gdshader.
# Only a small amount of diffused light extends outside the lens.
func _lamp_lenses():
    var dark=_lamp_level()
    var red=.12+.34*dark+.49*ride.brake
    for s in [-1,1]:
        if dark>.005:
            _soft(_projector(s,false),Vector2(28.,28.),Color(.78,.89,1.,.42*dark))
            _soft(_projector(s,true),Vector2(23.,23.),Color(.86,.95,1.,.35*dark))
        _soft(Vector2(s*25.,85.),Vector2(52,30),Color(1.,.027,.007,red))
        if ride.brake>.02 or dark>.005:
            _beam(Vector2(s*15,86.),Vector2(s*33,83.),3.1,Color(1.,.10+.18*ride.brake,.04,red))
    if ride.brake>.03:
        _soft(Vector2(0,19),Vector2(27,14),Color(1.,.016,.005,ride.brake*.70))
        _beam(Vector2(-6,19),Vector2(6,19),2.3,Color(1.,.17,.045,ride.brake))

func _flock():
    if tunnel>.03 or daylight==3 or quality==0:return
    for j in 4:
        var p=Vector2(fposmod(timer*147+view.x*.17-j*57+210,1420)-200,fposmod(view.y*.72+timer*28+absf(j-2.)*47,3200)-265)
        if p.y<0. or p.y>shape.y*.53:continue
        for s in [-1,1]:
            var wing=p+Vector2(-6,11*s)
            _beam(p,wing,3.4,Color("18262acc"))
            _beam(wing,p+Vector2(-3+7.*sin(timer*8+j),21*s),2.3,Color("1a2534c5"))

func _rims():
    for s in [-1,1]:
        for y in [-57.,56.]:
            var wheel=(0 if y<0 else 2)+(1 if s>0 else 0)
            var steer=sim.steer_at(s) if y<0 else 0.
            var hub_center=Vector2(s*(34.4 if y<0 else 35.),y)
            var at=hub_center+Vector2(s*8.15,0.).rotated(steer)
            var heatcol=Color("8795a5").lerp(Color("ff481a"),smoothstep(.27,.9,brake_heat))
            if brake_heat>.35:_soft(at,Vector2(34,57),Color(1.,.128,.018,(brake_heat-.35)*.86))
            _beam(at+Vector2(0,-12).rotated(steer),at+Vector2(0,12).rotated(steer),3.4,heatcol)
            if quality>0:
                var blur=smoothstep(24.,115.,sim.wheel_omega[wheel])
                var light=Color(.82,.87,.94,.87-.52*blur)
                for j in 4:
                    var angle=sim.wheel_angle[wheel]+j*PI*.5
                    var spoke=Vector2(s*2.3*cos(angle),10.4*sin(angle)).rotated(steer)
                    _beam(at+spoke*.38,at+spoke,1.55+blur,light)

func _ready():
    TranslationServer.set_locale("en")
    get_tree().auto_accept_quit = false
    get_tree().quit_on_go_back = false
    get_viewport().size_changed.connect(_layout)
    _layout()
    randomize()
    medals.resize(STAGES.size())
    medals.fill(0)
    best.resize(STAGES.size())
    best.fill(0)
    if config.load(SAVE)==OK:
        muted=bool(config.get_value("forest","muted",false))
        haptics=clampi(int(config.get_value("controls","haptics",2)),0,HAPTICS.size()-1)
        quality=clampi(int(config.get_value("render","quality",1)),0,2)
        high_rate=bool(config.get_value("render","fast",false))
        var highs=config.get_value("forest","points",[])
        for i in mini(highs.size(),best.size()):best[i]=maxi(0,int(highs[i]))
        var saved=config.get_value("forest","medals",[])
        for i in mini(STAGES.size(),saved.size()):
            medals[i]=clampi(int(saved[i]),0,3)
            if medals[i]>0:unlocked=mini(STAGES.size()-1,i+1)
        stage=clampi(int(config.get_value("forest","stage",0)),0,unlocked)
    modules=JSON.parse_string(FileAccess.get_file_as_string("res://route.json"))
    glow=GradientTexture2D.new()
    glow.width=128
    glow.height=128
    glow.fill=GradientTexture2D.FILL_RADIAL
    glow.fill_from=Vector2(.5,.5)
    glow.fill_to=Vector2(.5,0)
    var g:=Gradient.new()
    g.offsets=PackedFloat32Array([0,.25,.58,1])
    g.colors=PackedColorArray([Color.WHITE,Color(1,1,1,.67),Color(1,1,1,.18),Color(1,1,1,0)])
    glow.gradient=g
    for k in 32:lighting.append(load("res://art/angle%02d.png"%k))
    _load_pennants()
    _lighting_setup()
    _clouds()
    _setup_sound()
    _pan_bus(-.62,"Axle L")
    _pan_bus(.62,"Axle R")
    fly_pan=_pan_bus(0.,"Rail")
    for key in LOOPS+FX:
        var audio=AudioStreamPlayer.new()
        var file="bass" if key=="growl" else key.trim_suffix("_r")
        audio.stream=load("res://audio/%s.wav"%file)
        audio.bus=AudioServer.get_bus_name(track_bus)
        if file in ["rub","slide","scream"]:audio.bus="Axle R" if key.ends_with("_r") else "Axle L"
        if file=="passby":audio.bus="Rail"
        sounds[key]=audio
        add_child(audio)
        if key in LOOPS:
            audio.volume_db=-65
            audio.play()
    _load_stage(stage)

func _layout():
    var v=get_viewport_rect().size
    if v.x<1:return
    var z=min(v.x/WIDTH,v.y/1560.0)
    shape=Vector2(WIDTH,v.y/z)
    scale=Vector2(z,z)
    position=Vector2((v.x-WIDTH*z)*.5,0)
    if OS.get_name()=="Android":
        var a=DisplayServer.get_display_safe_area()
        var h=DisplayServer.screen_get_size().y
        if h>0 and a.size.y>0:
            safe=clampf(float(a.position.y)/h*shape.y,0,124)
            bottom=clampf(float(h-a.end.y)/h*shape.y,0,124)
    if not turns.is_empty():_camera(1.0)
    queue_redraw()


var sim=preload("res://dynamics.gd").new()
var lighting=[]
var smoke_maps=[]
var heat=0.0
var burst=0.0
var last_trail=Vector2.ZERO
var rpm=0.0
var spin=0.0
var modules=[]
const STAGES=[
    [0],[1],[2],[3,0],[4,1],[9,3],[6,2],[7,4],
    [8,6,3],[4,2,7],[5,0,9,1],[7,5,4,3,2],
    [3,5,0],[8,6,1],[4,3,7],[5,2,4],[1,7,9,0],[6,2,3,5],
    [7,1,4,6],[0,2,5,3,7],[4,7,1,2],[9,6,2,7],[2,7,4,3,1],[6,8,7,9,5]]
const NAMES=[
    "Green Valley", "Rainforest", "Pine Hills", "Autumn Run",
    "Misty Woods", "Maple Loop", "Snow Pass", "Shadow Grove",
    "Sky Loop", "Switchbacks", "Four Seasons", "Forest Finale",
    "Gold Rush","Clover Pass","Nightfall","Cinder Ridge","Frost Line","Alpine Sprint",
    "Summit Pass","Endurance","Wild Circuit","Redline Loop","Apex Trial","Grand Prix"]
var page=0
var practice=false
var try_mode=false
var bank=0.
var shift_up=false
var down_blip=0.
var motor_load=0.
var exit_push=0.
var release_at=0.
var near_edge=0.
var last_side=0.
var dust=[]
var temp=[0.,0.]
var track_bus=0
var echo:AudioEffectDelay

const TILE=8192.0
const MAP_WIDTH=4608.0
var stage=0
var medals=[]
var unlocked=0
var stars=0
var perfect=0
var span=0.0
var finish=0.0
var finish_time=0.0
var cue=false
var arc_start=.0
var cue_lead=.0
var held=false
var pointer=-9
var tilt=preload("res://tilt.gd").new()
var steering_line=false
var lane_view=0.
var error=0.0
var message=""
var flash=0.0
var result_time=0.0
var phase_before_map=Mode.READY

func _load_stage(index:int):
    stage=clampi(index,0,STAGES.size()-1)
    section_tex=-1
    daylight=SKY[stage]
    sky_tint=[Color(1.,.92,.86),Color.WHITE,Color(1.04,.83,.68),Color(.335,.434,.682)][daylight]
    var sections=STAGES[stage]
    span=TILE*sections.size()
    finish=span-96
    terrain.clear()
    turns.clear()
    road.clear()
    crossings.clear()
    for i in sections.size():
        var which=sections[i]
        terrain.append(load("res://art/valley%d.png"%which))
        var section=modules[which]
        var base=road.size()
        if not section.crossing.is_empty():
            var bridge=section.crossing
            var mid=Vector2(bridge.x,-bridge.y-i*TILE)
            var across=Vector2.UP.rotated(bridge.angle)
            var lateral=across.rotated(PI*.5)
            var corners=PackedVector2Array()
            var uv=PackedVector2Array()
            for xy in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
                var point=mid+across*xy.x*431.+lateral*xy.y*(bridge.half+3.)
                corners.append(point)
                uv.append(Vector2((point.x-section.center)/MAP_WIDTH+.5,(point.y+(i+1)*TILE)/(TILE+.9)))
            crossings.append({"centre":mid,"axis":across,"half":bridge.half,"until":turns.size()+1,
                "deck":bridge.deck,"index":i,"corners":corners,"uv":uv})
        for p in section.road:
            var y=p[1]+i*TILE
            road.append(Vector2(p[0],-y))

        for t in section.turns:
            var q=t.duplicate()
            for k in ["start","end","y","hy"]:q[k]+=i*TILE
            q.first=int(q.first)+base
            q.last=int(q.last)+base
            turns.append(q)
    road.append(Vector2(480,-span))
    cursor.build(road)
    for t in turns:
        t.entry=cursor.lengths[t.first]
        t.exit=cursor.lengths[t.last]
        t.pickup=t.entry+(Vector2(t.x,-t.hy)-road[t.first]).dot(Vector2.UP.rotated(t.inc))
    _set_backdrop()
    _quality()
    _reset()

func _reset():
    _reset_steering()
    ride=Chassis.new()
    sim=preload("res://dynamics.gd").new()
    sim.configure(stage)
    cursor.reset()
    preview_offset=Vector2.ZERO
    follow_target=Vector2.ZERO
    bridge_signs.clear()
    under_deck=0.
    cue_locked=false
    lane_view=0.
    bank=0.
    options=false
    kick=0.
    line_shift=0.
    last_leaf=0.
    leaf_rng.seed=123+stage
    particles.clear()
    chips.clear()
    slip_memory=0.
    rail_lock=0.
    pop_delay=0.
    flare=0.
    brake_heat=0.
    engine_thump=0.
    crash_v=Vector2.ZERO
    dust.clear()
    temp=[0.,0.]
    exit_push=0.
    last_side=0.
    near_edge=0.
    motor_load=0.
    down_blip=0.
    for key in sounds:
        sounds[key].stream_paused=false
        if key not in LOOPS:sounds[key].stop()
    phase=Mode.READY
    crash_reason=""
    age=0
    held=false
    pointer=-9
    hooked=false
    score=0
    gear=1
    _reset_motor()
    shift_time=0
    chain=0
    points=0
    reward=0
    zoom_level=1.0
    shake=0
    stars=0
    perfect=0
    flash=0
    cue=false
    message=""
    release_fade=0.0
    heat=0
    bars=0
    nitro=0
    burst=0
    rpm=0
    finish_time=0
    car=sim.position
    facing=0
    marks.clear()
    sparks.clear()
    smoke.clear()
    last_trail=Vector2.ZERO
    last_mark=Vector2.ZERO
    _target()
    _camera(1)
    queue_redraw()

func _target():
    if score>=turns.size():
        hub=Vector2(480,-finish)
        begin=finish+3000
        return
    turn=turns[score]
    begin=turn.start
    end=turn.end
    apex=turn.y
    hub=Vector2(turn.x,-turn.hy)
    side=turn.side

func _tree_density(biome:int)->float:
    return [1.,.96,.29,.88,.4,.79,.06,.36,.78,.73][biome]

func _set_backdrop():
    for t in tiles:
        remove_child(t)
        t.queue_free()
    tiles.clear()
    for i in range(-1,terrain.size()+1):
        var idx=posmod(i,terrain.size())
        var t=_layer(terrain[idx],preload("res://flow.gdshader"),-4)
        var biome=STAGES[stage][idx]
        t.material.set_shader_parameter("shade_map",DAPPLE)
        t.material.set_shader_parameter("trees",_tree_density(biome))
        t.material.set_shader_parameter("sun_gain",SUN_GAIN[daylight])
        t.material.set_shader_parameter("tile_origin",Vector2(modules[biome].center-MAP_WIDTH*.5,-(i+1)*TILE))
        t.material.set_shader_parameter("light",sky_tint)
        t.centered=false
        tiles.append(t)

func _camera(dt:float):
    var old_view=view
    var dx=sin(sim.heading+.23*sim.steer_angle)
    var speed=smoothstep(4,51,sim.speed)
    var pull=clampf(absf(sim.load_side)*.48,0,1)
    var load=clampf(sim.load_side*.41,-1,1)
    line_shift=lerpf(line_shift,load*35.,1.-exp(-dt*6.))
    kick=move_toward(kick,0.,dt*3.4)
    var target=1.052-.225*speed+.079*pull-.082*nitro-.036*kick-.027*smoothstep(0.,9.,sim.speed)
    bank=lerpf(bank,-deg_to_rad(3.65)*clampf(sim.load_side*.45,-1,1),1.-exp(-dt*6.4))
    var delta=hub-car
    var approach=0.
    if score<turns.size():
        approach=1. if hooked else 1.-smoothstep(100.,970.,_remaining())
        var fit=minf(1.0,665./(turn.radius+66.))
        target=lerpf(target,minf(target,fit),approach)
    zoom_level=lerpf(zoom_level,target,1.-exp(-dt*5.8))
    # Frame the pair, preserving lookahead on the straights. The view offset
    # follows the chassis instead of reversing abruptly when the loop heads south.
    var unit=Vector2.UP.rotated(sim.heading+.23*sim.steer_angle)
    var lane=0. if hooked else clampf(_lane_offset(),-90.,90.)*.48
    lane_view=lerpf(lane_view,lane,1.-exp(-dt*6.))
    var look=Vector2(-dx*(156.+speed*72.)-line_shift+lane_view,shape.y*(.03+.032*speed))
    var pair=Vector2(-.448*delta.x-unit.x*72.,-.44*delta.y-unit.y*140.-shape.y*.104)
    # Move the car forward on screen as the camera trails an acceleration.
    # Fade near a post before applying the existing safe-area constraints.
    var goal=look.lerp(pair,approach)+Vector2.UP.rotated(sim.course)*ride.camera_lag*(1.-.77*approach)
    var centre=Vector2(480.,shape.y*.61)
    var screen=centre+goal.rotated(bank)*zoom_level
    var car_top=safe+301.
    var car_bottom=_hud_limit()-209.
    screen.x=clampf(screen.x,130.,830.)
    screen.y=clampf(screen.y,car_top,car_bottom)
    if approach>.001:
        var projected=delta.rotated(bank)*zoom_level
        var aim=screen+projected
        var correction=aim.clamp(Vector2(111.,safe+266.),Vector2(849.,_hud_limit()-178.))-aim
        screen+=correction*approach
        screen=screen.clamp(Vector2(126.,car_top),Vector2(834.,car_bottom))
    # Smooth the constrained target, not the car. A new anchor can be on
    # the opposite side of the screen on the frame the cable lets go.
    var response=1.-exp(-dt*16.)
    follow_target=follow_target.lerp(screen-centre,response)
    preview_offset=preview_offset.move_toward(preview_offset.lerp(follow_target,response),dt*1190.)
    view=centre+preview_offset.rotated(-bank)/zoom_level-car
    var section=clampi(floori(-car.y/TILE),0,terrain.size()-1)
    var center=modules[STAGES[stage][section]].center
    var extent=MAP_WIDTH*.5-(485.+shape.y*.066)/zoom_level
    view.x=clampf(view.x,480-center-extent,480-center+extent)
    under_deck=0.
    for bridge in crossings:
        if not _is_below(bridge):continue
        var offset=car-bridge.centre
        if absf(offset.dot(bridge.axis))<430.:
            var h=bridge.half
            under_deck=maxf(under_deck,1.-smoothstep(h-75.,h+93.,absf(offset.cross(bridge.axis))))
    motion=Vector2.ZERO if dt>.2 else motion.lerp(((view-old_view)/maxf(dt,.00001)).limit_length(1020),minf(1,dt*15))
    lamp_origin=0.
    var active_y=-car.y-section*TILE
    var which=STAGES[stage][section]
    tunnel=0.0
    if which in [1,3,5,6]:
        var start=modules[which].turns[-1].end+246
        lamp_origin=section*TILE+start+65.
        tunnel=smoothstep(start-95,start+145,active_y)*(1-smoothstep(TILE-695,TILE-477,active_y))
    _scene_pose()

func _scene_pose():
    var focus=Vector2(480,shape.y*.61)
    frame_tf=Transform2D(bank,Vector2.ONE*zoom_level,0.,focus-focus.rotated(bank)*zoom_level)
    shake_xy=Vector2(sin(timer*116),sin(timer*97))*shake+Vector2.DOWN.rotated(sim.course)*ride.shift_kick*2.7
    if phase==Mode.RUN:
        shake_xy+=Vector2(ride.rim_hit*sin(timer*98.)*2.1,ride.road_noise*.56+ride.grip_hit*sin(timer*57.)*1.63)
    var travel=motion.rotated(bank)*(.0029+.00165*smoothstep(12.,50.,sim.speed)) if phase==Mode.RUN else Vector2.ZERO
    _light_pose()
    for k in tiles.size():
        var i=k-1
        var piece=modules[STAGES[stage][posmod(i,terrain.size())]]
        var at=Vector2(piece.center-MAP_WIDTH*.5,-(i+1)*TILE)+view+shake_xy
        var t=tiles[k]
        t.rotation=bank
        t.position=frame_tf*at
        t.scale=Vector2(MAP_WIDTH,TILE+.9)*zoom_level/t.texture.get_size()
        t.visible=t.position.y<=shape.y+250 and t.position.y+(TILE+1)*zoom_level> -250
        if t.visible:t.material.set_shader_parameter("flow",travel)
    _atmosphere(clampi(floori(-car.y/TILE),0,terrain.size()-1))

func _at(p:Vector2,a:=0.0):
    draw_set_transform_matrix(frame_tf*Transform2D(a,p))

func _remaining():
    if score>=turns.size():return 9999.0
    return turn.pickup-cursor.distance

func _persist():
    if not can_save:return
    config.set_value("controls","haptics",haptics)
    config.set_value("render","quality",quality)
    config.set_value("render","fast",high_rate)
    config.set_value("forest","medals",medals)
    config.set_value("forest","muted",muted)
    if not practice:config.set_value("forest","stage",stage)
    config.set_value("forest","points",best)
    config.save(SAVE)

func _play(key:String,db:float,pitch:=1.0):
    if muted:return
    sounds[key].volume_db=db
    sounds[key].pitch_scale=pitch
    sounds[key].play()

func _pause():
    if phase!=Mode.RUN:return
    _reset_steering()
    phase=Mode.PAUSE
    held=false
    pointer=-9
    for k in sounds:sounds[k].stream_paused=true
    queue_redraw()

func _resume(id:int):
    _centre_phone()
    phase=Mode.RUN
    if hooked:
        held=true
        pointer=id
    for k in sounds:
        sounds[k].stream_paused=false
        if muted:sounds[k].volume_db=-70
    queue_redraw()

func _map():
    _reset_steering()
    page=int(stage/12.0)
    try_mode=practice
    phase_before_map=phase
    phase=Mode.MAP
    pointer=-9
    held=false
    queue_redraw()

func _notification(what):
    if what==NOTIFICATION_APPLICATION_PAUSED or what==NOTIFICATION_APPLICATION_FOCUS_OUT:_pause()
    if what in [NOTIFICATION_WM_GO_BACK_REQUEST,NOTIFICATION_WM_CLOSE_REQUEST]:
        if options:
            options=false
            queue_redraw()
        elif phase==Mode.RUN:_pause()
        elif phase==Mode.MAP:
            phase=phase_before_map
            queue_redraw()
        elif phase==Mode.PAUSE:_reset()
        else:get_tree().quit()

func _lane_offset()->float:
    if score>=turns.size():return car.x-480.
    return (car-Vector2(turn.sx,-turn.start)).dot(Vector2.RIGHT.rotated(turn.inc))

func _hud_limit()->float:
    return shape.y-bottom-clampf(shape.y*.134,254.,286.)

func _reset_steering():
    tilt.reset()
    steering_line=false

func _centre_phone():
    steering_line=false
    tilt.calibrate(Input.get_gravity(),Input.get_accelerometer())

func _input(e):
    if e is InputEventScreenTouch:
        if e.canceled and e.index==pointer and hooked:
            _pause()
        else:
            _button(e.pressed and not e.canceled,to_local(e.position),e.index)
    elif e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and e.device!=-1:
        _button(e.pressed,to_local(e.position),-1)
    elif e is InputEventKey and not e.echo:
        if options:
            if e.pressed and e.keycode==KEY_ESCAPE:
                options=false
                queue_redraw()
            return
        if e.keycode==KEY_SPACE:_button(e.pressed,Vector2(480,shape.y*.5+85),-2)
        elif e.pressed and e.keycode in [KEY_P,KEY_ESCAPE]:
            if phase==Mode.RUN:_pause()
            elif phase==Mode.PAUSE:_resume(-2)
            elif phase==Mode.MAP:phase=phase_before_map
        elif e.pressed and e.keycode==KEY_R:_reset()
        elif e.pressed and e.keycode==KEY_M:
            muted=not muted
            _persist()

func _tile_rect(i:int)->Rect2:
    return Rect2(53+(i%3)*289,shape.y*.5-493+floori((i%12)/3.0)*257,276,239)

func _button(press:bool,p:Vector2,id:int):
    if not press:
        if pointer!=id:return
        pointer=-9
        held=false
        if phase==Mode.RUN and hooked:_release()
        return
    if phase==Mode.CRASH:return
    var y=p.y-shape.y*.5
    if options:
        _options_touch(p,y)
        return
    if (phase==Mode.READY and absf(p.y-safe-72)<61 and p.x>717) or (phase==Mode.PAUSE and absf(y+475)<58 and absf(p.x-480)<128):
        options=true
        queue_redraw()
        return
    if phase==Mode.MAP:
        if absf(y+557)<51:
            if p.x<322:page=0
            elif p.x<625:page=1
            else:try_mode=not try_mode
        elif y>578 and y<725:
            phase=phase_before_map
        else:
            for i in range(page*12,page*12+12):
                if _tile_rect(i).has_point(p) and (try_mode or i<=unlocked):
                    practice=try_mode
                    _load_stage(i)
                    _persist()
                    break
        queue_redraw()
        return
    if phase in [Mode.RESULT,Mode.PAUSE,Mode.WIN]:
        if absf(p.x-480)>315:return
        if absf(y-89)<58:
            if phase==Mode.PAUSE:_resume(id)
            elif phase==Mode.WIN and stage<STAGES.size()-1:
                _load_stage(stage+1)
                _persist()
            elif phase==Mode.WIN:_map()
            else:_reset()
        elif absf(y-224)<58:
            if phase==Mode.RESULT:_map()
            else:_reset()
        elif absf(y-344)<49 and phase!=Mode.RESULT:_map()
        elif absf(y+313)<55 and p.x>624:
            muted=not muted
            _persist()
        queue_redraw()
        return
    if p.distance_to(Vector2(70,safe+72))<76:
        if phase==Mode.READY:_map()
        else:_pause()
        return
    if phase==Mode.READY and absf(p.x-480)<210 and absf(p.y-(shape.y-bottom-86))<58:
        _map()
        return
    if held:return
    if phase==Mode.READY:
        _centre_phone()
        phase=Mode.RUN
        _play("rev",-5.0,.791)
    pointer=id
    held=true
    _try_attach()

func _window():
    return lerpf(.215,.108,stage/23.)

func _try_attach():
    if not held or hooked or score>=turns.size() or sim.speed<1.0:return
    var ahead=Vector2.UP.rotated(sim.heading)
    var line=hub-car
    # Pressing early queues a single catch. The post must be on the correct side.
    if cursor.distance<turn.entry-129. or ahead.dot(line)>1.3 or ahead.cross(line)*side<90.:return
    if _remaining() < -133. or line.length()>turn.radius+151.:return
    steering_line=false
    sim.attach(hub,turn.radius,side)
    turn_peak=0
    turn_edge=0
    near_edge=0.
    last_side=side
    sim.oversteer=0.
    shake=2.35
    _buzz(13,.54,true)
    ride.pulse_after=.115
    error=-absf(turn.out-turn.inc)+side*wrapf(sim.heading-turn.inc,-PI,PI)
    hooked=true
    # Match the cue to the time left in the turn, including boost speed.
    arc_start=maxf(.01,-error)
    cue_locked=false
    release_at=arc_start*sim.arm/maxf(1.,sim.speed*sim.units)
    cue_lead=(.2083 if stage<12 else .1583)*sim.speed*sim.units/sim.arm
    cue=false
    _play("latch",-20)
    if sim.speed>15:_play("valve",-23,1.14)
    _spray(car+line.normalized()*38,10)

# Predict once, near the exit, using the same fixed steps as the live car.
# The arm angle accumulates beyond 180 degrees even when heading wraps.
func _predict_exit():
    var probe=sim.duplicate_sim()
    var lead=error
    var step=1./120.
    var n=nitro
    var b=burst
    for i in 100:
        b=maxf(0,b-step)
        n=move_toward(n,1. if b>0 else 0.,step*5.2)
        probe.advance(step,sim.limit+n*5.7)
        lead+=absf(probe.yaw_speed)*step
        if lead>=0.:break
    if lead<0.:return
    var ideal=probe.contact-lead/maxf(.1,absf(probe.yaw_speed))
    release_at=maxf(.001,ideal-(.20 if stage<12 else .15)-.0083)
    cue_lead=(ideal-release_at)*absf(probe.yaw_speed)
    cue_locked=true

func _release():
    var win=_window()
    var good=absf(error)<=win*.70
    var valid=absf(error)<=win+.23
    sim.detach(win,turn.out,good)
    kick=1. if good else .51
    exit_push=1. if good else .53
    hooked=false
    if not valid:
        _impact("You released too late." if error>0 else "You released too early.")
        return
    _tally(good)
    score+=1
    if good:
        perfect+=1
        bars+=1
    else:bars=0
    if good and bars<3:
        _buzz(10,.33,true)
        ride.release_after=.077
    if bars>=3:
        burst=.94 if absf(wrapf(turn.out,-PI,PI))<.001 else .42
        _play("boost",-12)
        _play("blast",-10)
        _buzz(56,.85,true)
        shake=8.5
        bars=0
    _play("ping",-19 if good else -23,1.18 if good else .91)
    release_fade=.37
    message=gain_label
    gain_label=""
    flash=.84
    cue=false
    _target()

func _award():
    _reset_steering()
    stars=1+int(perfect*2>=turns.size())+int(perfect*5>=turns.size()*4)
    if not practice:
        best[stage]=maxi(best[stage],points)
        medals[stage]=maxi(medals[stage],stars)
        unlocked=maxi(unlocked,mini(stage+1,STAGES.size()-1))
    held=false
    pointer=-9
    phase=Mode.WIN
    result_time=age
    finish_time=timer
    _play("ping",-9,1.45)
    _persist()

func _drive(dt:float):
    shake=move_toward(shake,0,dt*37)
    _try_attach()
    burst=maxf(0,burst-dt)
    nitro=move_toward(nitro,1.0 if burst>0 else 0.0,dt*5.2)
    sim.oversteer=smoothstep(.07,.315,error)*smoothstep(62.,151.,sim.limit*3.6) if hooked else 0.
    # The cable owns the curved race line. Tilt is for the straights.
    # Once the player tilts on a straight, levelling out selects its centre.
    if not hooked and sim.free_time>.12 and absf(tilt.axis)>.016:
        steering_line=true
    if not hooked and steering_line:
        sim.steer(tilt.axis,true,_lane_offset(),turn.inc if score<turns.size() else 0.,_remaining())
    else:
        sim.steer(0.,false,0.,0.,0.)
    sim.advance(dt,sim.limit+nitro*5.7)
    exit_push=move_toward(exit_push,0,dt*2.8)
    car=sim.position
    facing=sim.body_yaw
    velocity=sim.speed*sim.units
    cursor.update(car)
    var axle=Vector2.UP.rotated(facing)*45
    var edge=maxf(_clearance(car+axle),_clearance(car-axle))
    near_edge=edge
    if sim.breakaway:
        _impact("Spinout! Release a little sooner.")
        return
    if edge>129:
        _impact("You went off track." if score>=turns.size() else "Hold before the turn to hook on.")
        return
    if hooked:
        error+=absf(sim.yaw_speed)*dt
        turn_peak=maxf(turn_peak,absf(sim.drift))
        turn_edge=maxf(turn_edge,edge)
        if not cue_locked and -error<=absf(sim.yaw_speed)*.46:_predict_exit()
        if cue_locked and sim.contact>=release_at and not cue:
            cue=true
            _buzz(19,.69,true)
        if error>_window()+.23:
            _impact("Release sooner on the next try.")
            return
    elif score<turns.size() and _remaining()< -133.:
        _impact("You missed the turn.")
        return
    if cursor.distance>=cursor.end_distance and score==turns.size():_award()
    release_fade=maxf(0,release_fade-dt)
    flash=maxf(0,flash-dt)

func _impact(reason:String):
    _reset_steering()
    crash_reason=reason
    crash_v=sim.motion*sim.units
    spin=signf(sim.yaw_speed+.001)*minf(2.3,.21*sim.speed)
    phase=Mode.CRASH
    shake=minf(18,sim.speed*1.6)
    age=0
    held=false
    pointer=-9
    hooked=false
    nitro=0
    _spray(car+Vector2.UP.rotated(facing)*59,32)
    _play("impact",-10)
    _buzz(72,1.,true)

func _physics_process(dt):
    if phase in [Mode.PAUSE,Mode.MAP] or options:return
    timer+=dt
    _audio(dt)
    if phase in [Mode.RESULT,Mode.WIN,Mode.READY]:
        if phase==Mode.READY:_scene_pose()
        if phase!=Mode.RESULT:queue_redraw()
        return
    age+=dt
    if phase==Mode.CRASH:
        var slow=.26*exp(-age*5.9)
        car+=crash_v*slow*dt
        facing+=spin*slow*3.4*dt
        zoom_level=lerpf(zoom_level,1.16,dt*3.8)
        shake=move_toward(shake,0,dt*54)
        if age>.67:phase=Mode.RESULT
    else:
        tilt.step(dt,Input.get_gyroscope(),Input.get_gravity(),Input.get_accelerometer())
        var steps=maxi(1,ceili(dt*120.-.0001))
        for i in steps:
            _drive(dt/steps)
            if phase!=Mode.RUN:break
        if phase==Mode.RUN:_feedback(dt)
        _trail(dt)
        _outdoor(dt)
        _camera(dt)
    if phase==Mode.CRASH:_scene_pose()
    _particles(dt)
    queue_redraw()

func _clearance(p:Vector2)->float:
    return cursor.clearance(p)

func _setup_sound():
    track_bus=AudioServer.bus_count
    AudioServer.add_bus()
    AudioServer.set_bus_name(track_bus,"Drive")
    echo=AudioEffectDelay.new()
    echo.tap1_delay_ms=66
    echo.tap2_delay_ms=124
    echo.tap1_pan=-.52
    echo.tap2_pan=.52
    echo.tap1_level_db=-70
    echo.tap2_level_db=-70
    echo.feedback_active=false
    AudioServer.add_bus_effect(track_bus,echo)
    var comp=AudioEffectCompressor.new()
    comp.threshold=-9
    comp.ratio=3.
    comp.gain=2.
    AudioServer.add_bus_effect(track_bus,comp)
    var limiter=AudioEffectLimiter.new()
    limiter.ceiling_db=-1.8
    AudioServer.add_bus_effect(track_bus,limiter)

func _exit_tree():
    for idx in aux_buses:
        if idx<AudioServer.bus_count:AudioServer.remove_bus(idx)
    if track_bus>0 and track_bus<AudioServer.bus_count:AudioServer.remove_bus(track_bus)

func _clouds():
    # Procedural density fields, generated once and sampled by both rear wheels.
    for j in 4:
        var pic=Image.create(96,96,false,Image.FORMAT_RGBA8)
        var noise=FastNoiseLite.new()
        noise.seed=937+j*543
        noise.frequency=.062
        noise.fractal_octaves=4
        for y in 96:
            for x in 96:
                var d=Vector2(x-47.5,y-47.5).length()/47.5
                var grain=noise.get_noise_2d(x,y)
                var a=(1.0-smoothstep(.15,.97,d+grain*.19))*(.50+grain*.49)
                pic.set_pixel(x,y,Color(1,1,1,clampf(a,0,1)))
        smoke_maps.append(ImageTexture.create_from_image(pic))

func _mark_strength(i:int)->float:
    var speed_factor=smoothstep(3.,11.,sim.speed)
    var rubbing=smoothstep(.95,5.8,sim.slide_speed[i])
    return clampf(sim.scrub[i]*rubbing*speed_factor*(.71+.28*sim.loads[i]),0.,1.)

func _trail(dt):
    var axle=Vector2.RIGHT.rotated(facing)
    var rear=car+Vector2.DOWN.rotated(facing)*56.
    var span_vec=axle*35.
    var l=rear-span_vec
    var left=_mark_strength(2)
    var right=_mark_strength(3)
    if maxf(left,right)>.012:
        if last_mark==Vector2.ZERO:
            last_mark=l
            track_span=span_vec*2
        elif last_mark.distance_to(l)>3. or (last_mark+track_span).distance_to(rear+span_vec)>3.:
            marks.append([last_mark,l,last_mark+track_span,rear+span_vec,left,timer,right,
                fposmod(sim.wheel_distance[2]*40.,64.),fposmod(sim.wheel_distance[3]*40.,64.)])
            last_mark=l
            track_span=span_vec*2
    else:last_mark=Vector2.ZERO
    var emit=rear.distance_to(last_trail)>[17.5,9.3,7.][quality]
    if emit:last_trail=rear
    var back=Vector2.DOWN.rotated(sim.course)
    var lateral=Vector2.RIGHT.rotated(sim.course)
    var rate=clampf(sim.speed/42.,.25,1.25)
    for j in 2:
        var s=j*2-1
        var i=j+2
        var skid=sim.scrub[i]
        var spin_heat=smoothstep(.025,.53,absf(sim.wheel_slip[i]))
        var heat_target=skid*(.79+.21*spin_heat)
        temp[j]=lerpf(temp[j],heat_target,1.-exp(-dt*(9. if heat_target>temp[j] else 5.2)))
        var power=smoothstep(.12,1.14,temp[j])*smoothstep(1.25,6.,sim.slide_speed[i])
        power*=clampf(.78+.18*sim.loads[i]+.13*spin_heat,0.,1.16)*smoothstep(3.,10.,sim.speed)
        if not emit:continue
        var xy=rear+span_vec*s
        var wind=back*randf_range(45.,118.)*rate*(1.+.26*spin_heat)+lateral*(randf_range(-14,14)-sim.load_side*31.+s*43.)
        if power>.026:
            smoke.append([xy,wind,0.,power,randi()%4,randf()*TAU,s*randf_range(1.,3.2),randf_range(.84,1.14),rate,temp[j],s])
        if near_edge>65 and _clearance(xy)>131.:
            dust.append([xy,wind*1.36,0.,randf_range(.35,.64),randi()%4])
    heat=(temp[0]+temp[1])*.5
    while smoke.size()>[49,92,122][quality]:smoke.pop_front()
    while dust.size()>[12,26,42][quality]:dust.pop_front()
    while marks.size()>350 or (not marks.is_empty() and timer-marks[0][5]>4.2):marks.pop_front()
    if hooked and randf()<dt*[10.,23.,33.][quality]:_spray(car+car.direction_to(hub)*39,1)

func _spray(p:Vector2,n:int):
    for i in n:
        sparks.append([p,Vector2.RIGHT.rotated(randf()*TAU)*randf_range(130,530),randf_range(.07,.22)])

func _particles(dt:float):
    for i in range(smoke.size()-1,-1,-1):
        var f=smoke[i]
        f[1]=f[1].rotated(sin(f[2]*9.+f[5])*dt*f[6]*1.48)*(1.-dt*1.3)
        if quality>0 and f[2]<.48:
            # Short-lived wake carried by the car, with counter-rotating vortices.
            var wake=(1.-f[2]/.48)*f[8]
            f[1]+=Vector2(f[10]*cos(13.*f[2])*88.,60.).rotated(sim.course)*dt*wake
        f[0]+=f[1]*dt
        f[2]+=dt
        if f[2]>=f[7]:smoke.remove_at(i)
    for i in range(dust.size()-1,-1,-1):
        var puff=dust[i]
        puff[0]+=puff[1]*dt
        puff[2]+=dt
        if puff[2]>=puff[3]:dust.remove_at(i)
    for i in range(sparks.size()-1,-1,-1):
        var f=sparks[i]
        f[0]+=f[1]*dt
        f[2]-=dt
        if f[2]<0:sparks.remove_at(i)

func _soft(p:Vector2,size:Vector2,c:Color):
    draw_texture_rect(glow,Rect2(p-size*.5,size),false,c)

func _beam(a:Vector2,b:Vector2,thickness:float,color:Color):
    draw_line(a,b,color,thickness,true)


# Both front wheels pivot about their steering axes. The hull masks the inside
# shoulder, leaving tread and the polished outer rim visible through the arches.
func _tires(center:Vector2,rear:bool):
    for s in [-1,1]:
        var wheel=(2 if rear else 0)+(1 if s>0 else 0)
        var steer=0. if rear else sim.steer_at(s)
        var local=Vector2(35.*s,56.) if rear else Vector2(34.4*s,-57.)
        var pivot=center+local.rotated(facing)
        var flex=sim.loads[wheel]-1.
        var scale_xy=Vector2(1.+flex*.108,1.-flex*.036)
        draw_set_transform_matrix(frame_tf*Transform2D(facing+steer,scale_xy,0.,pivot))
        draw_colored_polygon(PackedVector2Array([Vector2(-10,-16),Vector2(-7,-20),Vector2(7,-20),Vector2(10,-16),Vector2(10,16),Vector2(7,20),Vector2(-7,20),Vector2(-10,16)]),Color("0a0c11"))
        draw_rect(Rect2(-8,-15,16,30),Color("262831"))
        for j in [-5,0,5]:
            draw_line(Vector2(j,-16),Vector2(j,16),Color("090b10"),1.8)
        var pattern=fposmod(sim.wheel_angle[wheel]*8./TAU*12.,8.)
        var blur=smoothstep(30.,105.,sim.wheel_omega[wheel])
        for k in range(4):
            var y=-16+pattern+8*k
            draw_line(Vector2(-8,y),Vector2(8,y+1),Color(.45,.47,.5,.49-.34*blur),1.2+blur)
        draw_line(Vector2(s*8,-13),Vector2(s*8,13),Color("8493a3"),2.1,true)
        draw_line(Vector2(s*8,-6),Vector2(s*8,5),Color("f7fbff"),1.7,true)
    _at(Vector2.ZERO)

func _tally(good:bool):
    var degrees=rad_to_deg(turn_peak)
    var base=100
    gain_label="Good drift"
    if degrees>=26:
        base=250
        gain_label="Great drift"
    if turn_edge>=96:
        base=350
        gain_label="Near miss"
    if good:
        base=500
        gain_label="Perfect drift"
        if degrees>=36.:
            base=750
            gain_label="Extreme drift"
        if degrees>=44. and absf(error)<=_window()*.31:
            base=1000
            gain_label="Legendary drift"
    chain=mini(10,chain+1) if good or base>100 else 1
    reward=base*chain
    points+=reward

func _points_hud(y):
    _pill(Rect2(352,y+58,256,57),27,INK)
    _caption(SCORE_FONT,str(points),433,y+86,33,146)
    _caption(SCORE_FONT,"×"+str(maxi(1,chain)),549,y+86,32,85,GOLD)

func _brand(at:Vector2,text:String,c:Color):
    _at(at,-PI*.5)
    draw_rect(Rect2(-153,-18,327,68),Color(0,0,0,.26))
    draw_rect(Rect2(-166,-28,332,56),Color("111d2a"))
    draw_rect(Rect2(-166,-28,332,5),c)
    for i in [-1,1]:
        draw_rect(Rect2(i*156-5,-30,10,60),Color("f1eee0"))
    _title(text,0,0,39,276)
    var line=fposmod(timer*210+at.y*.03,296)-148
    _soft(Vector2(line,-7),Vector2(75,73),Color(c,.43))
    for j in range(-145,146,13):
        draw_rect(Rect2(j,20,8,4),Color(c,.95 if absf(j-line)<39 else .31))

func _pits(origin:Vector2,a:float,b:float):
    _at(origin)
    var length=b-a
    draw_rect(Rect2(11,-b,296,length),Color("393f4a"))
    draw_rect(Rect2(20,-b,274,length),Color("666c76"))
    draw_rect(Rect2(275,-b,9,length),Color("fbb835"))
    for s in [0,1]:
        var y=-b if s==0 else -a-59
        draw_rect(Rect2(20,y,260,59),Color("172331"))
        _title("Pit lane",148,y+30,40,244,GOLD)
    var n=floori((length-114)/277)
    for i in n:
        var yy=-a-64-(i+.5)*(length-128)/n
        var accent=[Color("20d9e8"),GOLD,Color("eb373e"),Color("fcfcfa")][i%4]
        draw_rect(Rect2(35,yy-125,234,250),Color("444e57"))
        for j in [-1,1]:
            draw_rect(Rect2(64,yy+117*j,201,4),Color.WHITE)
        draw_rect(Rect2(252,yy-117,5,238),accent)
        _soft(Vector2(182,yy+14),Vector2(173,278),Color(.01,.025,.05,.97))
        var tint=[Color(1,.22,.38),Color.WHITE,Color(.3,1,.65),Color(1,.55,.35)][i%4]
        draw_texture_rect(CAR,Rect2(116,yy-103,118,204),false,tint)
        # Garages, ribbed awnings and slicks stacked under the pit wall.
        draw_rect(Rect2(-31,yy-114,155,239),Color(0,.01,.03,.35))
        draw_rect(Rect2(-52,yy-125,142,242),Color("111c2a"))
        for j in range(10):
            draw_rect(Rect2(-48,yy-119+23*j,134,20),Color("283848"))
        draw_rect(Rect2(74,yy-122,13,233),accent)
        draw_string(SCORE_FONT,Vector2(-40,yy+9),"%02d"%(i+1),HORIZONTAL_ALIGNMENT_CENTER,104,41,Color.WHITE)
        for j in [-1,0,1]:
            draw_circle(Vector2(102,yy+34*j),16,Color("13161d"),true,-1,true)
            draw_circle(Vector2(102,yy+34*j),9,Color("53565d"),false,3,true)
    _brand(origin+Vector2(685,-a-length*.35),"RUSH  GT",GOLD)
    _brand(origin+Vector2(685,-a-length*.71),"APEX   //  07",MINT)

func _tube(origin:Vector2,a:float,b:float):
    _at(origin)
    draw_rect(Rect2(-1640,-b,4240,b-a),Color(.018,.039,.08,.87))
    for j in 17:
        var fade=.87*(1.-smoothstep(0.,17.,j))
        for xx in [-1640.,646.]:
            draw_rect(Rect2(xx,-a+14*j,1954,14.5),Color(.018,.039,.08,fade))
            draw_rect(Rect2(xx,-b-14*(j+1),1954,14.5),Color(.018,.039,.08,fade))
        draw_rect(Rect2(314,-a+5*j,332,5.3),Color(.018,.039,.08,fade))
        draw_rect(Rect2(314,-b-5*(j+1),332,5.3),Color(.018,.039,.08,fade))
    for s in [-1,1]:
        var x=480+s*211
        draw_rect(Rect2(x-54,-b,108,b-a),Color("172436"))
        draw_rect(Rect2(x-48,-b,96,b-a),Color("293d56"))
        for j in range(0,int(b-a),169):
            var p=Vector2(x,-a-j)
            draw_rect(Rect2(p.x-46,p.y-40,94,12),Color("0a1221"))
            var light=p+Vector2(-s*38,-65)
            var lamp=.73+.22*sin(timer*3.4-j*.012)
            _soft(light,Vector2(320,270),Color(.09,.74,1,.61*lamp))
            _beam(light-Vector2(0,45),light+Vector2(0,46),9.2,Color("a7f9ff"))
            _beam(light-Vector2(0,44),light+Vector2(0,45),4.4,Color.WHITE)
            _soft(p-Vector2(s*167,48),Vector2(227,185),Color(.45,.75,1,.24))
        _beam(Vector2(x-s*55,-a),Vector2(x-s*55,-b),6,Color("68eeff"))
        for y in [a,b]:
            var px=x+s*27
            draw_rect(Rect2(px-71,-y-40,142,80),Color("0b1626"))
            for k in range(-2,3):
                var c=Vector2(px+23*k,-y)
                _beam(c+Vector2(-9,33),c+Vector2(9,-33),12,GOLD)
    for y in [a,b]:
        _beam(Vector2(323,-y),Vector2(638,-y),9,Color(.4,.84,1,.7))
        _soft(Vector2(480,-y),Vector2(520,176),Color(.16,.66,1,.49))
    for j in range(0,int(b-a),198):
        _beam(Vector2(480,-a-j),Vector2(480,-a-j-65),4,Color(.87,.93,1,.52))
    _brand(origin+Vector2(811,-(a+b)*.5),"NEON   GT",MINT)

const DISTANCE_BOARDS = [
    preload("res://art/brake_10.png"),preload("res://art/brake_20.png"),preload("res://art/brake_30.png")]
const GRANDSTANDS = [preload("res://art/tribune_west.png"),preload("res://art/tribune_east.png")]
const BEACONS = [preload("res://art/beacon_west.png"),preload("res://art/beacon_east.png")]
const STRIPE = preload("res://art/timing_stripe.png")
const GRID_DISTANCE = 384.
var pennants=[[],[]]

func _load_pennants():
    for k in 2:
        for i in 8:
            pennants[k].append(load("res://art/pennant_%s%d.png"%[["west","east"][k],i]))

# The bridge repeats at each terrain seam. Cover each baked audience only once,
# including the far side of the final bridge where the road texture wraps.
func _trackside(origin:Vector2):
    _at(origin)
    var ambient=sky_tint.lerp(Color.WHITE,.08)
    for i in range(terrain.size()+1):
        var centre=Vector2(480,-i*TILE)
        var screen=frame_tf*(origin+centre)
        if screen.y< -480. or screen.y>shape.y+490.:continue
        for k in 2:
            var side=k*2-1
            var seat=centre+Vector2(287*side,-10)
            draw_texture_rect(GRANDSTANDS[k],Rect2(seat-Vector2(106,368),Vector2(212,736)),false,ambient)
    for distance in [GRID_DISTANCE,finish]:
        var line=Vector2(480,-distance)
        var screen=frame_tf*(origin+line)
        if screen.y< -218. or screen.y>shape.y+180.:continue
        draw_texture_rect(STRIPE,Rect2(line-Vector2(153,30),Vector2(306,60)),false,sky_tint.lerp(Color.WHITE,.44))
        for k in 2:
            var side=k*2-1
            var gate=line+Vector2(side*178,0)
            draw_texture_rect(BEACONS[k],Rect2(gate+Vector2(side*75-98,-86),Vector2(196,224)),false,ambient)
            var f=posmod(floori(timer*10.)+k*3,8) if quality>0 else 0
            draw_texture_rect(pennants[k][f],Rect2(gate+Vector2(side*57-54,-49),Vector2(108,88)),false,sky_tint.lerp(Color.WHITE,.24))
            if daylight==3 or quality>0:
                for j in range(-2,3):
                    var lamp=gate+Vector2(0,-10+j*14.84)
                    _soft(lamp,Vector2(28,28),Color(1.,.51,.055,.56 if daylight==3 else .21))
                    if daylight==3:draw_circle(lamp,3.2,Color("ffe298"))

func _board_position(i:int,metres:int)->Vector2:
    var t=turns[i]
    var f=Vector2.UP.rotated(t.inc)
    var normal=f.orthogonal()*t.side
    var p=Vector2(t.x,-t.hy)+normal*t.radius-f*metres*sim.units
    if i>0 and (p-Vector2(turns[i-1].ex,-turns[i-1].end)).dot(f)<140:return Vector2.INF
    if i==0 and -p.y<515:return Vector2.INF
    # Keep the face readable from above and allow for its wider footprint on a diagonal.
    return p+normal*(218.+10.*absf(sin(t.inc*2.)))

# Change the visible direction signs halfway round a crossover, when the
# bridge is behind the camera. Only the approaching branch needs guidance.
func _approach_board(i:int)->bool:
    for bridge in crossings:
        if bridge.deck<0 or (i!=bridge.until and i!=bridge.until-1):continue
        var loop=turns[bridge.until-1]
        var returning=cursor.distance>(loop.entry+loop.exit)*.5
        return returning==(i==bridge.until)
    return true

# Keep the measured post position. A partially covered face moves out to
# the parapet. Posts well inside an underpass are obscured by the deck.
func _plate_mount(i:int,at:Vector2)->Vector2:
    for bridge in crossings:
        var delta=at-bridge.centre
        if absf(delta.dot(bridge.axis))>535.:continue
        var across=delta.cross(bridge.axis)
        if absf(across)>bridge.half+62.:continue
        if bridge.deck>=0 and i==bridge.until:
            return at+bridge.axis.orthogonal()*(signf(across)*(bridge.half+16.)-across)
        var face=signf(across)*(bridge.half+30.)
        var shift=(face-across)/bridge.axis.x
        if absf(shift)>3.5*sim.units:return Vector2.INF
        return at+Vector2.UP*shift
    return at

func _circuit(origin:Vector2):
    _trackside(origin)
    bridge_signs.clear()
    for idx in terrain.size():
        var which=STAGES[stage][idx]
        var piece=modules[which]
        var a=idx*TILE+piece.turns[-1].end+246
        var b=(idx+1)*TILE-490
        if origin.y-b>shape.y+310 or origin.y-a< -300:continue
        if which in [1,3,5,6]:_tube(origin,a,b)
        else:_pits(origin,a,b)
    for i in range(maxi(0,score-1),mini(score+3,turns.size())):
        if not _approach_board(i):continue
        for j in 3:
            var p=_board_position(i,(j+1)*10)
            if not p.is_finite():continue
            var screen=frame_tf*(origin+p)
            if screen.y< -95. or screen.y>shape.y+95. or screen.x< -114. or screen.x>shape.x+114.:continue
            var enamel=sky_tint.lerp(Color.WHITE,.61)
            var mount=_plate_mount(i,p)
            if not mount.is_finite():continue
            if mount!=p:
                bridge_signs.append([mount,j])
            elif fposmod(-p.y,TILE)<407.:
                # The bridge has a guardrail instead of a dirt shoulder. Mount
                # only the face on it, keeping the distance along the road.
                _at(origin+Vector2(480.-turns[i].side*204.,p.y))
                _soft(Vector2(3,5),Vector2(110,80),Color(0,0,0,.68))
                draw_texture_rect_region(DISTANCE_BOARDS[j],Rect2(-37,-24,74,48),Rect2(24,46,264,174),enamel)
            else:
                _at(origin+p,wrapf(turns[i].inc,-PI,PI)*.12-turns[i].side*.055)
                draw_texture_rect(DISTANCE_BOARDS[j],Rect2(-52,-58,144,116),false,enamel)
    _at(origin)

func _is_below(bridge:Dictionary)->bool:
    return bridge.deck<0 or score<bridge.until

# Project the baked deck over the lower path, with the same UVs as the landscape.
# On the return leg both the car and its tyre marks pass over the upper roadway.
func _deck_cover(origin:Vector2):
    _at(origin)
    for bridge in crossings:
        if not _is_below(bridge):continue
        var v=car-bridge.centre
        if absf(v.dot(bridge.axis))>620. or absf(v.cross(bridge.axis))>630.:continue
        draw_colored_polygon(bridge.corners,Color.WHITE,bridge.uv,terrain[bridge.index])
    for board in bridge_signs:
        var p=board[0]
        if p.distance_to(car)<130.:continue
        _at(origin+p)
        _soft(Vector2(4,6),Vector2(113,81),Color(0,0,0,.7))
        draw_texture_rect_region(DISTANCE_BOARDS[board[1]],Rect2(-37,-24,74,48),Rect2(24,46,264,174),sky_tint.lerp(Color.WHITE,.61))
    _at(origin)

func _overhead(origin:Vector2):
    if tunnel<.005:return
    _at(origin)
    var z=fposmod(-car.y-lamp_origin+84.5,169.)-84.5
    _soft(car,Vector2(271,237),Color(.16,.66,1,(.035+.082*(1.-smoothstep(8.,80.,absf(z))))*tunnel))

func _speed_fx():
    if phase!=Mode.RUN:return
    var intensity=.35*smoothstep(7.,19.,sim.speed)+.65*smoothstep(12.,49.,sim.speed)
    for i in [7,15,22][quality]:
        var s=1 if i%2 else -1
        var d=posmod(i*43,153)
        var x=480+s*(478-d)
        var y=fposmod(i*253.7+view.y*2.15+timer*(428+13*i),shape.y+520)-275
        var h=Vector2(-sin(sim.heading)*.72+s*.19,1)*(70+posmod(i*41,197))*intensity
        var pt=Vector2(x,y)
        var alpha=intensity*(1.0-d/204.0)*.31
        if intensity>.06:
            _beam(pt,pt+h*.64,2.1,Color(.94,.99,1,alpha*.45))
            _beam(pt+h*.64,pt+h,2.9,Color(.94,.99,1,alpha))
    # Compact live speed and slip-angle readout, outside the driving line.
    var pos=Vector2(124,shape.y-bottom-116)
    draw_set_transform(pos)
    _pill(Rect2(-98,-65,196,129),30,Color("0e1821e6"))
    var kph=roundi(sim.speed*3.6)
    _caption(SCORE_FONT,str(kph),-29,-13,56,98)
    draw_string(SCORE_FONT,Vector2(13,5),"KM/H",HORIZONTAL_ALIGNMENT_CENTER,72,21,Color("ccd8dd"))
    for i in 12:
        var lit=float(i)/12<rpm
        draw_rect(Rect2(-75+i*13,22,10,11),(GOLD if i<9 else MINT) if lit else Color("364557"))
    draw_set_transform(Vector2.ZERO)
    _pill(Rect2(pos.x-87,pos.y-100,66,40),15,INK)
    draw_string(SCORE_FONT,pos+Vector2(-87,-70),"G"+str(gear),HORIZONTAL_ALIGNMENT_CENTER,66,24,GOLD)
    if absf(sim.drift)>.14:
        var at=Vector2(834,pos.y)
        _pill(Rect2(at.x-94,at.y-59,188,118),30,INK)
        _title("Drift",at.x,at.y-29,29,172,GOLD)
        draw_string(SCORE_FONT,at+Vector2(-90,32),str(roundi(absf(rad_to_deg(sim.drift))))+"°",HORIZONTAL_ALIGNMENT_CENTER,180,51,Color.WHITE)

func _draw():
    if not is_node_ready() or terrain.is_empty():return
    var origin=view+shake_xy
    _at(origin)

    for i in range(1,terrain.size()):
        if absf(i*TILE-origin.y+shape.y*.5)<shape.y*.5+680:_river(Vector2(480,-i*TILE))
    _circuit(origin)
    _track_life(origin)
    var body=origin+car
    var shell=body+ride.offset.rotated(facing)
    _at(shell,facing)
    _lamp_spill()
    _at(origin)
    _foliage(origin)
    for t in turns:
        var h=Vector2(t.x,-t.hy)
        var loc=frame_tf*(h+origin)
        if loc.y < -115 or loc.y>shape.y+115 or loc.x < -115 or loc.x>shape.x+115:continue
        _puck(h,h.is_equal_approx(hub) and _remaining()<1020 and score<turns.size())

    for pair in marks:
        for i in [0,2]:
            var alpha=pair[4+i]*clampf((4.2-(timer-pair[5]))*.58,0,1)
            if alpha<.01:continue
            if quality==0:
                _beam(pair[i],pair[i+1],10,Color(.029,.031,.046,.42*alpha))
            else:
                var axis=pair[i+1]-pair[i]
                var span=axis.length()
                if span<.01:continue
                var width=9.6+3.1*alpha
                _at(origin+pair[i],axis.angle()-PI*.5)
                draw_texture_rect_region(TREAD,Rect2(-width*.5,-.4,width,span+.8),Rect2(0,pair[7 if i==0 else 8],32,minf(span*2.,60.)),Color(.055,.042,.08,.72*alpha))
    # Contact patches stay with the tires while the sprung body translates above them.
    # Project the body once, including skylight occlusion. Contact shadows
    # track wheel load and steering independently, including inside the tunnel.
    _at(shell,facing)
    draw_texture_rect(SHADOW_ATLAS,Rect2(-SHADOW_SIZE*.5,SHADOW_SIZE),false)
    for s in [-1,1]:
        for ax in [-57,56]:
            var load=ride.load_at(sim,s,ax>0)
            var steer=sim.steer_at(s) if ax<0 else 0.
            var pivot=body+Vector2(s*(34.4 if ax<0 else 35.),ax).rotated(facing)
            _at(pivot,facing+steer)
            _soft(Vector2.ZERO,Vector2(42+5*load,62+4*load),Color(.033,.039,.057,.22+.13*load))
            if quality>0:_soft(Vector2.ZERO,Vector2(27.,46.),Color(.018,.021,.032,.32+.14*load))
    _at(origin)
    for f in smoke:
        var t=f[2]/f[7]
        var size_now=(28.+173.*smoothstep(0.,.78,t))*(.7+f[3]*.42)
        var opacity=f[3]*pow(1.-t,1.65)
        var w=size_now*(.92-.13*f[8])
        var h=size_now*(1.08+.37*f[8])
        _at(origin+f[0],f[5]+t*f[6])
        if quality>0 and t>.085:
            draw_texture_rect(smoke_maps[f[4]],Rect2(-w*.44+9.,-h*.4+13.,w,h),false,Color(.05,.04,.07,opacity*.19))
        var col=Color(.85,.89,.95).lerp(Color(1.,.91,.78),.36*(1.-tunnel))
        var halo=clampf(.55+.38*sin(.006*f[0].x+.004*f[0].y+timer*.32),0.,1.)
        col=col.lerp(Color(1.,.82,.61),(.43 if daylight==2 else .13)*halo)
        if daylight==3:col=col.lerp(Color(.46,.63,.81),.66)
        col=col.lerp(Color(.67,.69,.74),.37*smoothstep(.35,1.1,f[9])*(1.-tunnel))
        col.a=(.54+.15*clampf(f[9],0,1))*opacity
        draw_texture_rect(smoke_maps[f[4]],Rect2(-w*.5,-h*.5,w,h),false,col)
        if quality==2:
            draw_texture_rect(smoke_maps[(f[4]+2)%4],Rect2(-w*.64,-h*.72,w*.92,h*.63),false,Color(.98,.91,.83,.27*opacity*halo))
        if quality>0:draw_texture_rect(smoke_maps[(f[4]+1)%4],Rect2(-w*.42,-h*.42,w*.67,h*.67),false,Color(1.,.97,.9,.43*opacity))
    for f in dust:
        var t=f[2]/f[3]
        var d=21.+t*104.
        _at(origin+f[0],t*2.)
        draw_texture_rect(smoke_maps[f[4]],Rect2(-d*.5,-d*.5,d,d),false,Color(.83,.61,.36,.64*(1.-t)))
        for j in 3:draw_circle(Vector2.RIGHT.rotated(j*2.13+f[4])*d*.42,2.5*(1.-t),Color(.44,.27,.12,1.-t))
    _at(origin)
    if nitro>.025 or flare>.02:_exhaust()
    if hooked:_wire()
    _tires(body,true)
    _tires(body,false)
    _at(shell,facing)
    draw_texture_rect(lighting[current_plate],Rect2(-CAR_SIZE*.5,CAR_SIZE),false)
    _at(body,facing)
    _rims()
    _at(shell,facing)
    _lamp_lenses()
    _at(origin)
    for f in sparks:
        _beam(f[0],f[0]-f[1]*.047,2.1,Color(1,.64,.08,minf(1,f[2]*8)))
    draw_set_transform(Vector2.ZERO)
    _overhead(origin)
    _deck_cover(origin)
    draw_set_transform(Vector2.ZERO)
    if nitro>.02:
        for i in 12:
            var x=7+posmod(i*71,85)
            if i%2==1:x=WIDTH-x
            var y=fposmod(i*431+timer*1690,shape.y+550)-550
            _beam(Vector2(x,y),Vector2(x,y+196),2.2,Color(.46,.93,1,.41*nitro))
    if phase==Mode.CRASH and age<.19:
        draw_rect(Rect2(Vector2.ZERO,shape),Color(1,.5,.16,(.19-age)*1.25))
    if tunnel<.45:_weather()
    _flock()
    _speed_fx()
    draw_set_transform(Vector2.ZERO)
    _hud()

func _puck(p:Vector2,live:bool):
    _soft(p+Vector2(9,12),Vector2(123,123),Color(.02,.012,.02,.78))
    if live:
        var strength=.5+.5*cos(timer*5)
        _soft(p,Vector2(147,147),Color(1,.45,.01,.39))
        draw_arc(p,72+strength*3,0,TAU,90,Color(1,.68,.01,.63+.28*strength),2.2,true)
        if hooked and not cue:
            var pct=clampf((-error-cue_lead)/maxf(.001,arc_start-cue_lead),.002,1.)
            draw_arc(p,67,0,TAU,90,Color(0,0,0,.4),7,true)
            draw_arc(p,67,-PI*.5,-PI*.5+TAU*pct,90,GOLD,7,true)
        if hooked and cue:
            draw_arc(p,67,0,TAU,90,Color(1,.96,.8,.93),5,true)
            _soft(p,Vector2(192,192),Color(1,.68,0,.33))
    draw_texture_rect(HUB[1 if live else 0],Rect2(p-Vector2(51,51),Vector2(102,102)),false)
    if live:
        for w in [17,11,8]:
            draw_arc(p-Vector2(0,2),28,0,TAU,56,Color(1,.26,.008,.21),w,true)
        draw_arc(p-Vector2(0,2),28,0,TAU,56,Color("ffff9c"),2.5,true)

func _wire():
    var tip=car+car.direction_to(hub)*44
    var t=sim.tension
    var normal=(tip-hub).normalized().orthogonal()
    var ribbon=PackedVector2Array()
    for i in 11:
        var u=i*.1
        var wave=sin(u*PI)*(sin(timer*42.+u*TAU*1.3)*t*2.9+sin(timer*27)*7.*exp(-sim.contact*16.))
        ribbon.append(hub.lerp(tip,u)+normal*wave)
    var tint=GOLD.lerp(Color("ff7b08"),minf(1.,t*1.85)).lerp(Color("ff3022"),smoothstep(.53,.99,t))
    for v in [[24,.075],[13,.20],[8,.64]]:
        draw_polyline(ribbon,Color(tint,v[1]),v[0],true)
    draw_polyline(ribbon,tint,5.6,true)
    draw_polyline(ribbon,Color.WHITE if cue else tint.lightened(.43),3. if cue else 1.6,true)
    for p in [tip,hub]:
        _soft(p,Vector2(65,65),Color(tint,.94))
        _soft(p,Vector2(23,23),Color(1,1,.82,.98))

func _river(p:Vector2):
    for i in 32:
        var x=float(posmod(i*179,943))
        if absf(x-p.x)<226:continue
        var at=Vector2(x+fposmod(timer*31+i,38),p.y+posmod(i*123,311)-156+(x-p.x)*.22)
        var v=pow(maxf(0,sin(timer*3.8+i*12)),5)
        if v>.12:
            _beam(at,at+Vector2(11,2),2,Color(.94,1,1,v*.8))
            _soft(at,Vector2(28,18),Color(.7,1,1,v*.42))
    for i in 3:
        var h=p+Vector2(0,-195+55*i)
        _soft(h,Vector2(158,90),Color(.1,.98,1,.13))
        var outline=PackedVector2Array([h+Vector2(-45,12),h-Vector2(0,14),h+Vector2(45,12),h+Vector2(45,30),h+Vector2(0,5),h+Vector2(-45,30)])
        draw_colored_polygon(outline,Color(.66,1,.96,.83+.14*sin(timer*5+i)))

func _exhaust():
    for s in [-1,1]:
        var at=car+Vector2(19*s,96).rotated(facing)
        var d=Vector2.DOWN.rotated(facing)
        var side_vec=d.orthogonal()
        if nitro<.025:
            var tip=at+d*flare*(39+13*sin(69*timer+s))
            _soft(at+d*14,Vector2(60,89)*flare,Color(1,.34,.03,.96))
            _beam(at,tip,10*flare,Color(1.,.47,.066,.91))
            _beam(at,at.lerp(tip,.63),6*flare,Color.WHITE)
            continue
        var reach=maxf(30,nitro*(212+32*sin(timer*53+s)))
        _soft(at+d*106,Vector2(131,287)*nitro,Color(.28,.08,1,.65))
        _soft(at+d*54,Vector2(84,259)*nitro,Color(0,.44,1,.69))
        for idx in 4:
            var w=(18-4*idx)*nitro
            var c=[Color(.52,.12,1,.77),Color(.05,.41,1,.99),Color(.26,.92,1,.98),Color.WHITE][idx]
            var left=at+side_vec*w*.49
            var right=at-side_vec*w*.49
            draw_colored_polygon(PackedVector2Array([left,left+d*26+side_vec*w*.25,at+d*reach*(1-idx*.17),right+d*26-side_vec*w*.25,right]),c)
        _beam(at,at+d*reach*.17,6.1*nitro,Color(.86,1,1,1))
        _soft(at+7*d,Vector2(57,49)*nitro,Color(.56,.94,1,.98))
        for j in [3,7,11][quality]:
            var k=fposmod(timer*2+j*.28,1)
            var xy=at+d*k*reach+side_vec*sin(j*12.23)*31*k
            _beam(xy,xy+d*9,2,Color(.48,.92,1,1-k))

func _pill(rect:Rect2,r:int,tint:Color):
    var style=StyleBoxFlat.new()
    style.bg_color=tint
    style.set_corner_radius_all(r)
    style.corner_detail=16
    style.anti_aliasing=true
    draw_style_box(style,rect)

# Layout uses the cap height of the Latin faces. Keep compact labels on one
# line independently of the OS language and allow for italic overhang.
func _caption(font:Font, text:String, x:float, y:float, size:int, width:float, color:Color=Color.WHITE):
    var line=font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
    if line>width-6:
        size=maxi(1,floori(size*(width-6)/line))
    draw_string(font,Vector2(x-width*.5,y+size*.35),text,HORIZONTAL_ALIGNMENT_CENTER,width,size,color,TextServer.JUSTIFICATION_NONE,TextServer.DIRECTION_LTR)

func _title(text:String, x:float, y:float, size:int, width:float, color:Color=Color.WHITE):
    _caption(DISPLAY,text.to_upper(),x,y,size,width,color)

func _stripes(x:float,y:float,h:float,tint:Color):
    for i in 3:
        var dx=x+i*h*.34
        var p=Vector2(dx,y+h*.5)
        var skew=Vector2(h*.35,-h)
        var w=Vector2(h*.19,0)
        draw_colored_polygon(PackedVector2Array([p,p+w,p+w+skew,p+skew]),Color(tint,1-i*.26))

func _stage_no():
    return "STAGE %02d" % (stage+1)

func _weather():
    var kind=STAGES[stage][clampi(floori(-car.y/TILE),0,terrain.size()-1)]
    var autumn=kind in [3,5,9]
    var snow=kind==6
    var mist=kind in [1,4,7]
    if mist:
        for j in 5:
            var y=fposmod(j*517+view.y*.83,shape.y+490)-245
            var x=90+570*(j%2)+175*sin(timer*.4+j*4.6)
            _soft(Vector2(x,y),Vector2(1230,620),Color(.78,.93,.95,.15))
    if snow or autumn or mist:
        for j in ([25,53,73][quality] if snow else [7,16,23][quality]):
            var x=fposmod(j*373.76+55*sin(timer*1.6+j*2)+view.x*.6,1040)-40
            var y=fposmod(j*541.18+view.y*.88+timer*(34+fmod(j*15.3,112)),shape.y+160)-80
            if snow:
                draw_circle(Vector2(x,y),2+j%4,Color(1,1,1,.75),true,-1,true)
            elif autumn:
                draw_set_transform(Vector2(x,y),timer*2+j)
                draw_colored_polygon(PackedVector2Array([Vector2(-9,0),Vector2(-1,-5),Vector2(10,0),Vector2(2,6)]),Color("ffc349be") if j%2 else Color("ee7822bf"))
                draw_set_transform(Vector2.ZERO)
            else:_soft(Vector2(x,y),Vector2(29,29),Color(.84,1,.45,.65))

func _star(at:Vector2,r:float,gold:bool):
    var pts=PackedVector2Array()
    for i in 10:pts.append(at+Vector2.UP.rotated(i*PI/5)*r*(.52 if i%2 else 1.0))
    if gold:_soft(at,Vector2.ONE*r*3,Color(1,.63,.03,.24))
    draw_colored_polygon(pts,GOLD if gold else Color("445260"))
    pts.append(pts[0])
    draw_polyline(pts,Color("ffea7e") if gold else Color("70818b"),1.8,true)

func _hud():
    var y=safe+72
    draw_circle(Vector2(70,y),47,Color(.035,.044,.055,.82),true,-1,true)
    if phase==Mode.READY:
        for j in [-1,1]:
            for k in [-1,1]:_pill(Rect2(61+j*12,y-9+k*12,18,18),4,Color.WHITE)
    else:
        for j in [-1,1]:_pill(Rect2(63+j*13,y-20,14,40),6,Color.WHITE)
    _pill(Rect2(286,y-42,388,84),39,Color("0b131ff0"))
    _title(("TEST %02d"%(stage+1)) if practice else _stage_no(),392,y-6,37,162,MINT if practice else Color.WHITE)
    draw_rect(Rect2(484,y-21,2,32),Color("52606f"))
    _caption(SCORE_FONT,"%d / %d" % [score,turns.size()],569,y-6,32,148,GOLD)
    _pill(Rect2(336,y+27,285,5),2,Color(.4,.5,.5,.45))
    var progress=clampf((cursor.distance-212)/(cursor.end_distance-212),0,1)
    if progress>.02:_pill(Rect2(336,y+27,285*progress,5),2,GOLD)

    if phase==Mode.READY:_settings_key(Vector2(830,y))
    else:
        _pill(Rect2(745,y-43,191,86),43,Color(.04,.053,.065,.88))
        draw_colored_polygon(PackedVector2Array([Vector2(799,y-28),Vector2(766,y+5),Vector2(787,y+5),Vector2(776,y+27),Vector2(811,y-7),Vector2(790,y-7)]),GOLD)
        for i in 3:

            var tf=Transform2D.IDENTITY
            tf.x=Vector2(1,0)
            tf.y=Vector2(-.52,1)
            tf.origin=Vector2(834+32*i,y)
            draw_set_transform_matrix(tf)
            _pill(Rect2(-11,-17,22,34),5,MINT if nitro>.01 else (GOLD if i<bars else Color("575c60")))
        draw_set_transform(Vector2.ZERO)


    var py=shape.y-bottom
    if phase==Mode.RUN:_points_hud(y)
    if phase==Mode.READY:
        # The entire playfield accepts a hold. Keep the stage picker separate.
        _pill(Rect2(148,py-391,664,235),42,Color("0c1521f2"))
        _stripes(188,py-326,30,GOLD)
        _stripes(737,py-326,30,GOLD)
        _title(NAMES[stage],480,py-326,69,484,GOLD)
        _caption(BODY,"Tilt to steer  /  %d km/h"%sim.LIMITS[stage] if practice else "Tilt left or right to steer.",480,py-254,32,616,MINT if practice else Color.WHITE)
        _caption(BODY,"Hold to drift. Release on white.",480,py-208,30,610,Color("dae5ed"))
        _pill(Rect2(282,py-133,396,94),42,Color("101a28f2"))
        _title("Stage select",480,py-86,40,355)
    elif phase==Mode.RUN:
        if flash>0 and not hooked:
            var at=frame_tf*(car+view)+Vector2(0,-178-55*(.84-flash))
            at.x=clampf(at.x,163,797)
            var feedback=message if gain_label.is_empty() else "%s / %s" % [message,gain_label]
            _pill(Rect2(at.x-154,at.y-59,308,112),30,INK)
            _title(feedback,at.x,at.y-24,37,284)
            _caption(SCORE_FONT,"+%d  ×%d" % [reward,chain],at.x,at.y+21,33,260,GOLD)
        var hint=""
        if score==turns.size():hint="Final stretch"
        elif hooked and cue:hint="Release!"
        elif stage<2 and hooked:hint="Hold"
        elif not held and (stage<2 or steering_line) and _remaining()<490:hint="Hold now"
        if hint!="":
            var urgent=cue and hooked
            _pill(Rect2(318,py-147,324,91),43,GOLD if urgent else INK)
            _title(hint,480,py-102,48 if urgent else 43,285,INK if urgent else Color.WHITE)
    if phase==Mode.MAP:_draw_map()
    elif phase in [Mode.PAUSE,Mode.RESULT,Mode.WIN]:_panel()
    if phase==Mode.PAUSE:_settings_key(Vector2(480,shape.y*.5-475))
    if options:_options_panel()
    if position.x>0.1:
        var w=position.x/scale.x+2
        draw_rect(Rect2(-w,0,w,shape.y),Color("101720"))
        draw_rect(Rect2(960,0,w,shape.y),Color("101720"))

func _panel():
    var mid=shape.y*.5
    var paused=phase==Mode.PAUSE
    var win=phase==Mode.WIN
    draw_rect(Rect2(Vector2.ZERO,shape),Color(.02,.032,.06,.50))
    _pill(Rect2(131,mid-390,698,857),56,Color("101c26fa"))
    _title(_stage_no(),480,mid-312,38,191,GOLD)
    _caption(SCORE_FONT,"%d PTS"%points,259,mid-312,25,184,Color("e8eef5"))
    _pill(Rect2(635,mid-346,157,68),29,Color("293946"))
    _title("Sound off" if muted else "Sound on",714,mid-312,29,145,Color("eef6fb"))
    draw_rect(Rect2(192,mid-255,576,2),Color("314150"))
    var headline="Paused" if paused else "Try again"
    if win:headline="Test complete" if practice else ("Cup complete" if stage in [11,23] else "Stage clear")
    _title(headline,480,mid-192,78,609)
    if win:
        for j in 3:
            var elapsed=timer-finish_time-j*.145
            var pop=1+.17*sin(clampf(elapsed*10,0,PI))
            _star(Vector2(480+(j-1)*123,mid-97+abs(j-1)*7),pop*(47 if j==1 else 39),j<stars and elapsed>=0)
        _caption(BODY,"Perfect turns   %d / %d" % [perfect,turns.size()],480,mid-12,29,575,Color("d0e2e9"))
    else:
        _caption(BODY,"Release when the ring turns white." if paused else crash_reason,480,mid-93,30,612,Color("e5f1f3"))
        _title("Turns   %d / %d" % [score,turns.size()],480,mid-23,36,500,GOLD)
    _pill(Rect2(206,mid+31,548,116),44,GOLD)
    var action="Next stage" if stage<STAGES.size()-1 else "All stages"
    if paused:action="Hold to resume" if hooked else "Resume"
    if phase==Mode.RESULT:action="Retry"
    _title(action,480,mid+88,49,508,Color("101c26"))
    _pill(Rect2(206,mid+170,548,108),43,Color("293946"))
    _title("Stage select" if phase==Mode.RESULT else "Restart",480,mid+224,44,500)
    if phase!=Mode.RESULT:_title("Stage select",480,mid+337,37,500,GOLD)
    _caption(BODY,"Includes ElevenLabs SFX  ·  elevenlabs.io",480,mid+411,21,588,Color("a3bcc9"))

func _draw_map():
    var mid=shape.y*.5
    draw_rect(Rect2(Vector2.ZERO,shape),Color("07131ef4"))
    _stripes(56,mid-662,46,GOLD)
    _title("Test drive" if try_mode else "Drift Rush",302,mid-663,72,389)
    for i in 3:
        var rect=Rect2(53+289*i,mid-595,276,78)
        var chosen=(i==page if i<2 else try_mode)
        var col=(MINT if i==2 else GOLD) if chosen else Color("263747")
        _pill(rect,27,col)
        _title(["Forest Cup","Pro Cup","Practice"][i],rect.get_center().x,mid-557,36,254,INK if chosen else Color.WHITE)
    var total=medals.reduce(func(a,b):return a+b,0)
    _pill(Rect2(639,mid-707,266,91),38,Color("1e3040"))
    _star(Vector2(699,mid-662),27,true)
    _caption(SCORE_FONT,"%d / %d" % [total,STAGES.size()*3],806,mid-662,35,148)
    for i in range(page*12,page*12+12):
        var r=_tile_rect(i)
        var c=r.get_center()
        var open=try_mode or i<=unlocked
        var accent=Color(["b5df53","49d797","a0e354","ffb649","5bd6bc","ff8751","b3e2ff","5ac785","c7dd56","ff9e54"][STAGES[i][0]])
        if i==stage:_pill(r.grow(4),35,GOLD)
        _pill(r,31,Color("213646") if open else Color("152737"))
        _title("%02d"%(i+1),c.x-95,c.y-84,34,66,accent if open else Color("99acba"))
        if best[i]>0:_caption(SCORE_FONT,"%d"%best[i],c.x+56,c.y-83,22,124,GOLD)
        var path=PackedVector2Array()
        var v=modules[STAGES[i][0]].road
        for n in range(0,v.size(),12):
            var p=v[n]
            if p[1]<500 or p[1]>TILE-730:continue
            path.append(c+Vector2((p[1]-TILE*.5)*.032,(p[0]-modules[STAGES[i][0]].center)*.028-26))
        draw_polyline(path,Color("0a141e"),18,true)
        draw_polyline(path,accent if open else Color("516675"),8,true)
        draw_circle(path[0],8,accent if open else Color("516675"),true,-1,true)
        _title(NAMES[i],c.x,c.y+33,36,249,Color.WHITE if open else Color("abbfcc"))
        if try_mode:
            _caption(SCORE_FONT,"%d KM/H"%sim.LIMITS[i],c.x,c.y+81,22,234,MINT)
        elif open:
            for j in 3:_star(c+Vector2((j-1)*49,80),19,j<medals[i])
        else:
            draw_arc(c+Vector2(0,74),10,PI,TAU,18,Color("78909f"),4,true)
            _pill(Rect2(c.x-15,c.y+73,30,21),5,Color("78909f"))
    _pill(Rect2(277,mid+585,406,109),48,GOLD)
    _title("Back",480,mid+639,45,350,INK)
