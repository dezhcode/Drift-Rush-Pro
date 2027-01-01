extends SceneTree
# Fixed garage and race resources, hit targets and transitions.
var g
var failed=false

func _initialize():
    call_deferred("go")

func check(ok:bool,note:String):
    if not ok:
        print("FAIL ",note)
        failed=true

func touch(on:bool,p:Vector2,id:int=4,cancel:=false):
    var e=InputEventScreenTouch.new()
    e.index=id
    e.pressed=on
    e.position=g.to_global(p)
    e.canceled=cancel
    g._input(e)

func drag(p:Vector2,id:int=4):
    var e=InputEventScreenDrag.new()
    e.index=id
    e.position=g.to_global(p)
    g._input(e)

func tap(key:String,i:=0):
    var p=g.lobby.frame(g)*g.lobby.box(g,key,i).get_center()
    touch(true,p)
    touch(false,p)

func go():
    g=load("res://rush.tscn").instantiate()
    root.add_child(g)
    g.can_save=false
    g.muted=true
    g.set_physics_process(false)
    await process_frame
    check(g.phase==g.Mode.HOME,"opens at garage")
    check(g.lobby.GARAGE.get_size()==Vector2(1280,1280),"garage render")
    check(g.lobby.SEASON_COVER.get_size()==Vector2(1600,900),"cover")
    for i in 80:
        var texture=load("res://art/courses/%02d.png"%(i+1))
        check(texture.get_size()==Vector2(320,160),"course image %d"%(i+1))
    for quality in 3:
        g.quality=quality
        g.shape=Vector2(960,[1560,1706,2134][quality])
        g.safe=[72.,0.,95.][quality]
        g.bottom=[55.,0.,84.][quality]
        var shot=g.lobby.garage_rect(g)
        check(shot.position.x<=0 and shot.end.x>=960,"fixed image spans lobby")
        var y=g.lobby.box(g,"seasons").position.y
        for location in [Vector2(147,y-84),Vector2(480,y*.57)]:
            var p=g.lobby.frame(g)*location
            touch(true,p)
            drag(p+Vector2(320,14))
            drag(p-Vector2(260,5),5)
            touch(false,p)
            await process_frame
            check(g.phase==g.Mode.HOME and not g.options,"touch and swipe are inert")
            check(g.lobby.garage_rect(g)==shot,"static photo")
            check(g.find_children("*","SubViewport",true,false).is_empty(),"no 3D viewport")
        tap("seasons")
        tap("home")
        check(g.phase==g.Mode.HOME,"return to fixed photo")
    tap("race")
    await process_frame
    check(g.phase==g.Mode.RUN and not g.held,"race starts")
    check(g.lighting.size()==32,"all racing directions")
    g.queue_free()
    await process_frame
    await create_timer(.55).timeout
    print("GARAGE ", "FAIL" if failed else "PASS")
    quit(1 if failed else 0)
