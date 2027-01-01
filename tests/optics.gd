extends SceneTree
# Confirm the local origins against both Blender projection and the shipped plate pixels.
var failed=false
func _initialize():
    call_deferred("go")
func check(valid,msg):
    if not valid:
        if not failed:print("FAIL ",msg)
        failed=true

func go():
    var g=load("res://rush.tscn").instantiate()
    root.add_child(g)
    g.can_save=false
    g.set_physics_process(false)
    g.muted=true
    await process_frame
    var samples=0
    var minimum=1.
    var worst=0.
    var tilt=deg_to_rad(12.)
    for k in 32:
        var frame=g.lighting[k].get_image()
        check(frame.get_size()==Vector2i(g.PLATE_SIZE),"plate dimensions")
        for side in [-1,1]:
            for j in [-1,1]:
                var x=side*(29.8+j*2.35)
                var y=(77.-j*3.)*cos(tilt)+26.8*sin(tilt)
                var px=Vector2(x,-y)*498./212.+g.PLATE_SIZE*.5
                var pixel=frame.get_pixel(floori(px.x),floori(px.y))
                var core=minf(pixel.r,minf(pixel.g,pixel.b))
                minimum=minf(core,minimum)
                check(core>.85 and pixel.a>.97,"lens pixel %s %s"%[k,px])
                var lens=g._projector(side,j>0)
                var uv=lens/g.CAR_SIZE+Vector2(.5,.5)
                worst=maxf(worst,(uv*g.PLATE_SIZE).distance_to(px))
                for pitch in [-3.,0.,4.]:
                    var length=363.*(1.-.016*pitch)*(.51 if j>0 else 1.)
                    var beam=g._beam_rect(lens,133. if j>0 else 184.,length)
                    var bottom=beam.position+Vector2(beam.size.x*.5,beam.size.y)
                    var frame_tf=Transform2D(.043,Vector2(.89,.89),0.,Vector2(32.,-11.))
                    var shell=frame_tf*Transform2D(TAU*k/32.,Vector2(476.,934.+pitch))
                    var point=shell*(g.CAR_SIZE*(px/g.PLATE_SIZE-Vector2(.5,.5)))
                    check(point.distance_to(shell*bottom)<.001,"beam and shell alignment")
                    var axis=beam_axis(shell,beam)
                    check(axis.distance_to(-shell.y.normalized())<.0001,"parallel beams")
                    samples+=1
    check(worst<.0001,"projection calibration")
    print("32 plates. Samples ",samples,", minimum lens RGB ",minimum,", max error in pixels ",worst)
    for player in g.sounds.values():player.stop()
    g.queue_free()
    await process_frame
    await create_timer(.48).timeout
    print("OPTICS ", "FAIL" if failed else "PASS")
    quit(1 if failed else 0)

func beam_axis(body,beam):
    return body.basis_xform(Vector2(0.,-beam.size.y)).normalized()
