extends SceneTree
var failed=false
func _initialize():
    call_deferred("go")
func check(b,note):
    if not b:
        failed=true
        print("FAIL ",note)
func go():
    var g=load("res://rush.tscn").instantiate()
    root.add_child(g)
    g.can_save=false
    g.set_physics_process(false)
    g.muted=true
    await process_frame
    var cache=[]
    for i in 10:cache.append(load("res://art/valley%d.png"%i))
    var count=0
    var positions=[]
    var textures=[g.STRIPE]
    textures.append_array(g.BEACONS)
    textures.append_array(g.DISTANCE_BOARDS)
    textures.append_array(g.GRANDSTANDS)
    for row in g.pennants:
        check(row.size()==8,"animation frames")
        textures.append_array(row)
    for tex in textures:
        var im=tex.get_image()
        check(im.has_mipmaps(),tex.resource_path)
        check(im.get_used_rect().size.x>40,"empty image")
        if OS.has_environment("TRACK_ART"):
            im.clear_mipmaps()
            im.convert(Image.FORMAT_RGBA8)
            var key=tex.resource_path.get_file().get_basename()
            print(key," ",im.get_size())
            var out=FileAccess.open(OS.get_environment("TRACK_ART")+"/"+key+".rgba",FileAccess.WRITE)
            out.store_buffer(im.get_data())
            out.close()
    for stage in 24:
        g._load_stage(stage)
        g.quality=stage%3
        check(g.finish==g.span-96.,"finish moved")
        for bridge in g.crossings:
            if bridge.deck<0:continue
            var loop=g.turns[bridge.until-1]
            g.cursor.distance=loop.entry
            check(g._approach_board(bridge.until-1) and not g._approach_board(bridge.until),"lower signs")
            g.cursor.distance=loop.exit
            check(not g._approach_board(bridge.until-1) and g._approach_board(bridge.until),"upper signs")
        g.cursor.reset()
        for i in g.turns.size():
            var t=g.turns[i]
            var f=Vector2.UP.rotated(t.inc)
            for m in [10,20,30]:
                var p=g._board_position(i,m)
                if not p.is_finite():continue
                var h=Vector2(t.x,-t.hy)
                var base=h+f.orthogonal()*t.side*t.radius
                check(absf((base-p).dot(f)-m*g.sim.units)<.01,"distance")
                check((p-base).dot(f.orthogonal()*t.side)>217.,"clearance")
                var mount=g._plate_mount(i,p)
                for bridge in g.crossings:
                    if not mount.is_finite():continue
                    var d=mount-bridge.centre
                    if absf(d.dot(bridge.axis))<=508.:
                        check(absf(d.cross(bridge.axis))>=bridge.half+14.,"marker on bridge roadway")
                if stage==3 and i==0 and mount.is_finite():positions.append(mount)
                count+=1
        for y in [212.,717.,g.finish-250.]:
            g.car=Vector2(480,-y)
            g._camera(1.)
            g.queue_redraw()
            await process_frame
    check(positions.size()==3,"Autumn Run must have all three signs")
    print("Autumn ",positions)
    print("TRACKSIDE ",count," positions, 24 stages. ","FAIL" if failed else "PASS")
    for a in g.sounds.values():a.stop()
    cache.clear()
    g.queue_free()
    await process_frame
    await create_timer(.38).timeout
    quit(1 if failed else 0)
