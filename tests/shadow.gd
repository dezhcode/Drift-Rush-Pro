extends SceneTree
# Check the actual imported atlas, not just the offline linear-light source.
var failed=false
func check(ok,msg):
    if not ok:
        failed=true
        print("FAIL ",msg)
func _initialize():
    call_deferred("go")
func go():
    var player=load("res://rush.tscn").instantiate()
    root.add_child(player)
    player.can_save=false
    player.set_physics_process(false)
    var atlas=player.SHADOW_ATLAS.get_image()
    check(atlas.get_size()==Vector2i(1408,880),"atlas size")
    for slot in 32:
        var start=Vector2i(slot%8*176,floori(slot/8.)*220)
        for x in range(0,176,3):
            for y in [0,1,218,219]:
                var c=atlas.get_pixelv(start+Vector2i(x,y))
                check(c.r+c.g+c.b<.01,"top or bottom border")
        for y in range(0,220,3):
            for x in [0,1,174,175]:
                var c=atlas.get_pixelv(start+Vector2i(x,y))
                check(c.r+c.g+c.b<.01,"left or right border")
        var core=atlas.get_pixelv(start+Vector2i(88,110))
        check(core.b>.94,"diffuse occlusion under chassis")
        var transition=0
        var slide=Vector2.RIGHT.rotated(slot*TAU/32.)
        for step in range(0,105):
            var sample_at=start+Vector2i(88,110)+Vector2i(slide*step)
            if sample_at.x<start.x or sample_at.x>=start.x+176:break
            var sun=atlas.get_pixelv(sample_at).r
            if sun>.1 and sun<.9:transition+=1
        check(transition>=5,"soft edge on plate "+str(slot))
    for phase in 4:
        for i in range(-360,361):
            var yaw=deg_to_rad(i*.5)
            var mix_data=player._shadow_frames(yaw,phase)
            var expected=player.SUN_VECTOR[phase].angle()
            var actual=yaw+(mix_data.x+mix_data.z)*TAU/32.
            check(absf(wrapf(expected-actual,-PI,PI))<.00001,"world direction")
            check(int(mix_data.y)==(int(mix_data.x)+1)%32,"interpolation seam")
    for level in [0,1,3,23]:
        player._load_stage(level)
        for quality in 3:
            player.quality=quality
            player._quality()
            player._scene_pose()
            player.queue_redraw()
            await process_frame
            var params=player.material.get_shader_parameter("shadow_frames")
            check(params==player._shadow_frames(player.facing,player.daylight),"shader binding")
    print("SHADOW ", "FAIL" if failed else "PASS")
    for node in player.sounds.values():node.stop()
    player.queue_free()
    await process_frame
    await create_timer(.45).timeout
    quit(1 if failed else 0)
