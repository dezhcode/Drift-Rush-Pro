extends RefCounted
# In portrait, Godot reports gravity in screen-relative device coordinates.
# The right edge moving down makes gravity.x positive, in any playing posture.
const DEAD := deg_to_rad(2.0)
const FULL := deg_to_rad(18.0)
var down := Vector3.ZERO
var centre := 0.0
var axis := 0.0
var missing := 0.0
var centred := false

func reset():
    down=Vector3.ZERO
    centre=0.
    axis=0.
    missing=0.
    centred=false

func _valid(v:Vector3)->bool:
    return v.is_finite() and v.length_squared()>42.25 and v.length_squared()<169.

func calibrate(gravity:Vector3,acceleration:Vector3):
    reset()
    step(0.,Vector3.ZERO,gravity,acceleration)

func step(dt:float,gyro:Vector3,gravity:Vector3,acceleration:Vector3):
    var reliable=_valid(gravity)
    var measured=gravity if reliable else acceleration
    if not _valid(measured):
        # Wait for the first real measurement after app focus is restored.
        missing+=dt
        if missing>.10:axis=move_toward(axis,0.,dt*8.)
        return
    missing=0.
    measured=measured.normalized()
    if not centred:
        down=measured
        centre=asin(clampf(down.x,-1.,1.))
        centred=true
        return
    # Inverse rotation advances the gravity vector in the moving handset frame.
    # An absolute reference prevents accumulating bias and works if gyro is absent.
    var speed=gyro.length()
    if gyro.is_finite() and speed>.006 and speed<12.:
        down=down.rotated(gyro/speed,-speed*dt)
    var gain=11. if reliable else 7.
    if gyro.is_zero_approx():gain=23. if reliable else 14.
    down=down.lerp(measured,1.-exp(-dt*gain)).normalized()
    var angle=asin(clampf(down.x,-1.,1.))-centre
    var u=clampf((absf(angle)-DEAD)/(FULL-DEAD),0.,1.)
    var target=signf(angle)*u*(.68+.32*u)
    axis=lerpf(axis,target,1.-exp(-dt*29.))
    if absf(axis)<.004 and target==0.:axis=0.
