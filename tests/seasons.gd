extends SceneTree
# Isolated real touch + save migration checks for the garage and the season boundary.
var g
var failed=false

func _initialize():
    call_deferred("go")

func check(value:bool,what:String):
    if not value:
        print("FAIL ",what)
        failed=true

func tap(key:String,i:=0):
    var at=g.lobby.frame(g)*g.lobby.box(g,key,i).get_center()
    for pressed in [true,false]:
        var event=InputEventScreenTouch.new()
        event.position=g.to_global(at)
        event.index=3
        event.pressed=pressed
        g._input(event)

func spawn():
    g=load("res://rush.tscn").instantiate()
    root.add_child(g)
    g.set_physics_process(false)

func go():
    if OS.get_environment("DRIFT_ISOLATED")!="1":
        quit(2)
        return
    var old=ConfigFile.new()
    var wins=[]
    var records=[]
    for i in 24:
        wins.append(1+i%3)
        records.append(1000+i)
    old.set_value("forest","medals",wins)
    old.set_value("forest","points",records)
    old.set_value("forest","stage",23)
    old.set_value("forest","muted",true)
    old.save("user://valley.cfg")
    spawn()
    await process_frame
    check(g.phase==g.Mode.HOME and g.stage==23 and g.unlocked==24,"legacy profile")
    check(g.medals.size()==80 and g.best.size()==80 and g.medals.count(0)==56,"extended profile")
    for j in 24:check(g.medals[j]==wins[j] and g.best[j]==records[j],"record "+str(j))
    check(g.Campaign.SLOTS==10 and g.Campaign.RELEASED==[1],"published seasons")
    check(g.lobby.PAGES==7 and (g.lobby.PAGES-1)*g.Campaign.PER_PAGE<g.STAGES.size() and g.lobby.PAGES*g.Campaign.PER_PAGE>=g.STAGES.size(),"all stages accessible")
    check(g.NAMES.size()==80 and g.STAGES.size()==80 and g.SKY.size()==80 and g.sim.LIMITS.size()==80,"data rows")
    var routes={}
    for i in 80:
        check(not routes.has(str(g.STAGES[i])),"distinct routes")
        routes[str(g.STAGES[i])]=true
        check(g.NAMES.count(g.NAMES[i])==1 and g.SKY[i] in [0,1,2,3],"stage data")
        for piece in g.STAGES[i]:check(piece>=0 and piece<g.modules.size(),"section")
    for dim in [[1560,124,124],[1706,0,0],[2134,95,84]]:
        g.shape=Vector2(960,dim[0])
        g.safe=dim[1]
        g.bottom=dim[2]
        var area=Rect2(0,g.safe,960,g.shape.y-g.safe-g.bottom)
        for key in ["setup","race","stages","seasons","current","home","back","garage","practice"]:
            check(area.encloses(g.lobby.frame(g)*g.lobby.box(g,key)),"insets "+key)
        var garage_art=Vector2(480,600)
        g._button(true,garage_art,0)
        check(g.phase==g.Mode.HOME,"no accidental race")
        tap("setup")
        check(g.options,"settings")
        g._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
        check(not g.options and g.phase==g.Mode.HOME,"close settings")
        tap("seasons")
        await process_frame
        for n in 9:
            tap("soon",n)
            check(g.phase==g.Mode.SEASONS and not g.practice,"locked season "+str(n+2))
        tap("current")
        check(g.phase==g.Mode.MAP and g.page==1,"current page")
        for p in 7:
            tap("tab",p)
            check(g.page==p,"page "+str(p))
            for i in range(p*12,mini(p*12+12,80)):check(area.encloses(g._tile_rect(i)),"card safe")
            await process_frame
        tap("tile",79)
        check(g.stage==23 and g.phase==g.Mode.MAP,"locked stage")
        tap("back")
        check(g.phase==g.Mode.SEASONS,"back to seasons")
        tap("home")
        check(g.phase==g.Mode.HOME,"back home")
    tap("stages")
    tap("garage")
    check(g.phase==g.Mode.SEASONS,"shortcut to seasons")
    tap("home")
    tap("stages")
    tap("tab",6)
    tap("practice")
    tap("tile",79)
    check(g.stage==79 and g.practice and g.phase==g.Mode.HOME,"practice selection")
    tap("race")
    check(g.phase==g.Mode.RUN and not g.held,"explicit start")
    g._award()
    check(g.unlocked==24 and g.medals[79]==0 and g.best[79]==0,"no practice records")
    g._button(true,Vector2(480,g.shape.y*.5+89),0)
    check(g.phase==g.Mode.MAP and g.page==6,"practice boundary")
    tap("garage")
    check(g.phase==g.Mode.HOME and not g.practice and g.stage==23,"return from practice")
    for i in range(24,80):
        tap("stages")
        tap("tab",floori(i/12.))
        tap("tile",i)
        check(g.stage==i and g.phase==g.Mode.HOME and not g.practice,"pick "+str(i))
        tap("race")
        check(g.phase==g.Mode.RUN,"start")
        g.perfect=g.turns.size()
        g.points=12345
        g._award()
        check(g.unlocked==mini(79,i+1) and g.medals[i]==3,"progress")
        if i<79:
            g._garage()
            check(g.stage==i+1,"next race on returning to garage")
    g._button(true,Vector2(480,g.shape.y*.5+89),0)
    check(g.phase==g.Mode.MAP and g.page==6 and g.stage==79,"final stage cannot start season 02")
    tap("garage")
    tap("seasons")
    for n in 9:
        tap("soon",n)
        check(g.phase==g.Mode.SEASONS,"still locked even after season 01")
    g.queue_free()
    await process_frame
    spawn()
    check(g.medals.count(0)==0 and g.stage==79 and g.best[79]==12345 and g.unlocked==79,"saved all stages")
    g.queue_free()
    await process_frame
    var old60=ConfigFile.new()
    var old60_medals=[]
    var old60_best=[]
    for i in 60:
        old60_medals.append(3)
        old60_best.append(9000+i)
    old60.set_value("forest","medals",old60_medals)
    old60.set_value("forest","points",old60_best)
    old60.set_value("forest","stage",59)
    old60.save("user://valley.cfg")
    spawn()
    await process_frame
    check(g.unlocked==60 and g.stage==59 and g.medals.count(0)==20,"60-stage migration")
    for i in 60:check(g.medals[i]==3 and g.best[i]==9000+i,"60-stage record "+str(i))
    g.queue_free()
    await process_frame
    await create_timer(.45).timeout
    print("SEASONS ", "FAIL" if failed else "PASS")
    quit(1 if failed else 0)
