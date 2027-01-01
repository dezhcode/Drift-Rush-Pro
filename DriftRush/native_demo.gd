extends SceneTree
# Automated demo of native engine rendering and the real stage.
var g
var tick=0
var delay=0
func _initialize():
    call_deferred("go")
func go():
    g=load("res://rush.tscn").instantiate()
    root.add_child(g)
    g.can_save=false
    g.muted=false
    g.quality=1
    g.high_rate=false
    g.set_physics_process(false)
    g._load_stage(10)
func step():
    if tick==32:
        g._button(true,Vector2(150,870),1)
        g._button(false,Vector2.ZERO,1)
    if g.phase==g.Mode.RUN:
        if not g.held and g.score<g.turns.size() and g._remaining()<=190:g._button(true,Vector2(156,634),1)
        if g.hooked and g.cue:
            delay+=1
            if delay>=13:
                delay=0
                g._button(false,Vector2.ZERO,1)
    var oldgear=g.gear
    g._physics_process(1./60.)
    if tick%12==0 or oldgear!=g.gear:
        print("drive ",tick," stage ",g.stage+1," gear ",g.gear," km/h ",roundi(g.sim.speed*3.6)," rpm ",roundi(g.rpm*8100.)," load ",roundi(g.motor_load*100.)," hooked ",int(g.hooked)," score ",g.score," native frames ",g.native_frames," rear axle km/h ",roundi((g.sim.wheel_omega[2]+g.sim.wheel_omega[3])*.5*g.sim.WHEEL_RADIUS*3.6)," drift deg ",roundi(absf(rad_to_deg(g.sim.drift)))," engine gain ",snappedf(g.native_player.volume_linear,.01)," squeal ",snappedf(g.sounds["scream"].volume_linear+g.sounds["scream_r"].volume_linear,.001)," slide ",snappedf(g.sounds["slide"].volume_linear+g.sounds["slide_r"].volume_linear,.001)," pedal ",snappedf(g.audio_pedal,.001)," boost ",snappedf(g.native_boost,.001)," pulses ",g.audio_pulses)
    tick+=1
func _process(_dt):
    if not g:return false
    for j in 2:
        step()
    if g.native_failed or g.phase==g.Mode.RESULT or g.phase==g.Mode.CRASH:
        print("FAILED: ",g.native_failed," ",g.crash_reason)
        quit(1)
        return true
    if tick>=1440:
        print("NATIVE DEMO ", "PASS" if g.native_frames>700000 else "FAIL"," score ",g.score," native frames ",g.native_frames," skips ",g.native_playback.get_skips()," physical backfires ",g.native_model.pop_count()," corrections ",g.audio_pulses," profiles ",g.audio_profile_count)
        quit(0 if g.native_frames>700000 else 1)
        return true
    return false
