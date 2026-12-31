extends SceneTree
# Automated demo of the real scene for --write-movie. No saved game changes.
var g
var tick=0
var age=0
func _initialize():
    call_deferred("go")
func go():
    g=load("res://rush.tscn").instantiate()
    root.add_child(g)
    g.can_save=false
    g.muted=false
    g.quality=2
    if OS.get_environment("AUDIO_ONLY")=="1":g.hide()
    g.high_rate=false
    g.set_physics_process(false)
    g._load_stage(0)
func tap(on:bool):
    var e=InputEventScreenTouch.new()
    e.index=0
    e.pressed=on
    e.position=g.to_global(Vector2(193,820))
    g._input(e)
func advance():
    if age==32:tap(true)
    if g.phase==g.Mode.RUN:
        if not g.held and g.score<g.turns.size() and g._remaining()<=190:tap(true)
        if g.hooked and g.error>=-absf(g.sim.yaw_speed)/120.:tap(false)
    var previous=g.gear
    g._physics_process(1./60)
    if previous!=g.gear or tick%12==0:
        print("drive ",tick," ",g.stage+1," ",g.gear," ",roundi(g.sim.speed*3.6)," ",roundi(g.rpm*8100.)," ",roundi(g.motor_load*100.)," ",int(g.hooked))
    age+=1

func _process(_dt):
    if not g:return false
    advance()
    tick+=1
    if tick==376:
        print("Forest scores ",g.score," perfect ",g.perfect)
        g._load_stage(23)
        age=0
    if tick==965:
        print("Pro scores ",g.score," perfect ",g.perfect)
        for a in g.sounds.values():a.stop()
        g.muted=true
    if g.phase==g.Mode.RESULT:
        print("Demo failed ",g.crash_reason)
        return true
    return tick>971
