extends RefCounted

const Campaign = preload("res://campaign.gd")
const GARAGE = preload("res://art/garage.png")
const SEASON_COVER = preload("res://art/season01.png")
var course_images:Dictionary={}
var image_page:=-1
const DARK = Color("0d1016")
const PANEL = Color("1e242e")
const FG = Color("f6f7fa")
const MUTED = Color("adb7c7")
const DIM = Color("758195")
const GOLD = Color("ffcd13")
const MINT = Color("68edd2")
const PAGES = 7
const PAD = 48.0
var outlines:Dictionary = {}

# Preserve the order of every section so stages sharing an opening can be
# distinguished. Cache only the simplified points, never a texture per stage.
func _outline(g,index:int,at:Vector2,tint:Color):
    if not outlines.has(index):
        var parts=g.STAGES[index]
        var raw=PackedVector2Array()
        var low=480.
        var high=480.
        for k in parts.size():
            var pts=g.modules[parts[k]].road
            for j in range(0,pts.size(),32):
                var p=pts[j]
                low=minf(low,p[0])
                high=maxf(high,p[0])
                raw.append(Vector2(214.*(k+p[1]/g.TILE)/parts.size()-107.,p[0]))
        raw.append(Vector2(107.,480.))
        for j in raw.size():
            raw[j].y=46.*((raw[j].y-low)/maxf(1.,high-low)-.5)
        outlines[index]=raw
    var line:PackedVector2Array=outlines[index]
    var curve=Transform2D(0.,at)*line
    g.draw_polyline(curve,tint,6.,true)
    g.draw_circle(curve[0],8.,FG if tint!=DIM else DIM)


# Fit all controls inside the Android safe area. Extend the garage on tall phones.
func frame(g) -> Transform2D:
    var h:float=g.shape.y-g.safe-g.bottom
    var z=minf(1.,h/1560.)
    return Transform2D(0.,Vector2.ONE*z,0.,Vector2(480.*(1.-z),g.safe))

func height(g) -> float:
    return maxf(1560.,g.shape.y-g.safe-g.bottom)

# Shared by the painter, touch routing and navigation tests.
func box(g, key:String, i:int=0) -> Rect2:
    var h=height(g)
    var y=h-660
    var mid=h*.5
    match key:
        "setup":return Rect2(804,43,112,112)
        "seasons":return Rect2(PAD,y,864,178)
        "stages":return Rect2(PAD,h-236,295,140)
        "race":return Rect2(363,h-236,549,140)
        "current":return Rect2(PAD,mid-564,864,310)
        "soon":return Rect2(PAD+(i%3)*294,mid-122+floorf(i/3.)*190,276,172)
        "home":return Rect2(PAD,mid+522,864,132)
        "tab":return Rect2(PAD+i*124,mid-575,116,92)
        "tile":return Rect2(PAD+(i%3)*294,mid-458+floorf((i%Campaign.PER_PAGE)/3.)*242,276,224)
        "back":return Rect2(PAD,mid+531,210,120)
        "garage":return Rect2(275,mid+531,276,120)
        "practice":return Rect2(568,mid+531,344,120)
    return Rect2()

func hit(g,key:String,p:Vector2,i:int=0) -> bool:
    return box(g,key,i).has_point(frame(g).affine_inverse()*p)

func draw(g):
    g.draw_rect(Rect2(-480,0,1920,g.shape.y),DARK)
    g.draw_set_transform_matrix(frame(g))
    if g.phase==g.Mode.HOME:_home(g)
    elif g.phase==g.Mode.SEASONS:_seasons(g)
    else:_stages(g)
    g.draw_set_transform(Vector2.ZERO)

func _plate(g,r:Rect2,c:Color,cut:float=18.):
    var a=r.position
    var b=r.end
    g.draw_colored_polygon(PackedVector2Array([a,Vector2(b.x-cut,a.y),Vector2(b.x,a.y+cut),
        b,Vector2(a.x+cut,b.y),Vector2(a.x,b.y-cut)]),c)

func _fade(g,r:Rect2,a:Color,b:Color,horizontal:=false):
    var xy=PackedVector2Array([r.position,Vector2(r.end.x,r.position.y),r.end,Vector2(r.position.x,r.end.y)])
    var colors=PackedColorArray([a,b,b,a] if horizontal else [a,a,b,b])
    g.draw_polygon(xy,colors)

func _chevron(g,p:Vector2,w:float,c:Color):
    g.draw_polyline(PackedVector2Array([p+Vector2(-w*.5,-absf(w)*1.25),p+Vector2(w*.5,0),p+Vector2(-w*.5,absf(w)*1.25)]),c,8,true)

func _lock(g,p:Vector2,s:float,c:Color):
    g.draw_arc(p+Vector2(0,-s*.2),s*.55,PI,TAU,24,c,s*.25,true)
    g._pill(Rect2(p+Vector2(-s*.88,-s*.24),Vector2(1.76,1.27)*s),int(s*.21),c)
    g.draw_circle(p+Vector2(0,s*.32),s*.18,DARK)

func _grid(g,p:Vector2):
    for x in [-1,1]:
        for y in [-1,1]:
            g._pill(Rect2(p+Vector2(x*12-9,y*12-9),Vector2(18,18)),3,FG)

func _stars(g,p:Vector2):
    var n:int=g.medals.reduce(func(a,b):return a+b,0)
    _plate(g,Rect2(p.x-112,p.y-47,224,94),Color("11171ff0"))
    g._star(p+Vector2(-70,0),26,true)
    g._title("%d / %d"%[n,g.STAGES.size()*3],p.x+28,p.y,38,144)

func _progress(g,r:Rect2):
    var done:int=g.medals.size()-g.medals.count(0)
    var count:int=g.medals.size()
    var unit=(r.size.x-150.)/count
    for i in count:
        g.draw_rect(Rect2(r.position.x+i*unit,r.position.y,unit-2.,r.size.y),GOLD if i<done else Color("424c5c"))
    g._title("%d / %d"%[done,count],r.end.x-63,r.get_center().y,36,128,FG)

# One fixed, pre-rendered photograph. Resizing only changes its framing.
func garage_rect(g)->Rect2:
    var y=box(g,"seasons").position.y
    var size=clampf(y*.96,960.,1100.)
    return Rect2((960.-size)*.5,y-size+20.,size,size)

func _home(g):
    var h=height(g)
    var r=box(g,"seasons")
    var y=r.position.y
    var shot=garage_rect(g)
    var top=shot.position.y
    g.draw_texture_rect(GARAGE,shot,false)
    _fade(g,Rect2(0,top,960,205),DARK,Color(DARK,0))
    _fade(g,Rect2(0,y-158,960,179),Color(DARK,0),DARK)
    g._title("DRIFT",145,68,86,209)
    g._title("RUSH",132,138,88,189,GOLD)
    g._title("GP",253,154,47,62,GOLD)
    _stars(g,Vector2(664,99))
    var settings=box(g,"setup")
    _plate(g,settings.grow(-8),Color("11171ff0"))
    for j in 3:
        var p=settings.get_center()+Vector2(0,19*(j-1))
        g.draw_line(p-Vector2(25,0),p+Vector2(25,0),FG,5,true)
        g.draw_circle(p+Vector2(11 if j==1 else -9,0),8,FG)
    _plate(g,r,Color("1a202a"),22)
    g._stripes(76,y+55,37,GOLD)
    g._title("Season %02d"%Campaign.CURRENT,246,y+56,54,248)
    g.draw_circle(Vector2(400,y+56),7,MINT)
    g._caption(g.BODY,"NORMAL",489,y+56,29,148,MINT)
    g._title("All seasons",724,y+56,36,220,MUTED)
    _chevron(g,Vector2(863,y+56),11,GOLD)
    _progress(g,Rect2(80,y+116,800,17))
    g._title("Test %02d"%(g.stage+1) if g.practice else g._stage_no(),137,y+266,47,188,MINT if g.practice else GOLD)
    for i in 3:g._star(Vector2(265+47*i,y+266),19,i<g.medals[g.stage])
    var label:String=g.NAMES[g.stage].to_upper()
    var width=minf(594.,g.DISPLAY.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,96).x+24)
    g._title(label,42+width*.5,y+352,96,width)
    var bends=0
    for part in g.STAGES[g.stage]:bends+=g.modules[part].turns.size()
    g._title("%d turns"%bends,785,y+267,34,205,MUTED)
    _outline(g,g.stage,Vector2(782,y+352),GOLD)
    var stages=box(g,"stages")
    _plate(g,stages,Color("2b3341"),23)
    _grid(g,stages.get_center()+Vector2(-86,0))
    g._title("Stages",stages.get_center().x+33,stages.get_center().y,49,178)
    var race=box(g,"race")
    _plate(g,race,GOLD,23)
    g._stripes(race.position.x+28,race.get_center().y,65,Color("181d27"))
    g._title("Test drive" if g.practice else "Race",race.get_center().x,race.get_center().y,74,298,DARK)
    for j in 2:_chevron(g,Vector2(824+30*j,race.get_center().y),19,DARK)
    g._caption(g.BODY,"Practice   /   Results won’t be saved" if g.practice else "Tilt to steer. Hold to drift. Release on white.",480,h-46,28,858,MUTED)

func _seasons(g):
    var mid=height(g)*.5
    g._stripes(52,mid-674,48,GOLD)
    g._title("Seasons",279,mid-674,80,330)
    _stars(g,Vector2(800,mid-674))
    var r=box(g,"current")
    var y=r.position.y
    _plate(g,r,Color("222935"))
    var photo=Rect2(223,y,689,310)
    g.draw_texture_rect_region(SEASON_COVER,photo,Rect2(0,64,1600,720))
    _fade(g,Rect2(223,y,412,310),Color("222935"),Color("22293500"),true)
    g._title("Season %02d"%Campaign.CURRENT,225,y+74,73,314,GOLD)
    g._caption(g.BODY,"NORMAL",148,y+148,30,155,FG)
    g._title("%d stages"%g.STAGES.size(),336,y+148,36,171,FG)
    _progress(g,Rect2(79,y+230,383,16))
    _plate(g,Rect2(620,y+232,276,63),Color("11171fee"),12)
    g._title("06  /  Maple Loop",758,y+264,32,260,FG)
    g._title("Coming soon",200,mid-197,48,310,MUTED)
    g.draw_rect(Rect2(370,mid-198,542,3),Color("303948"))
    for i in range(Campaign.SLOTS-1):
        var card=box(g,"soon",i)
        var at=card.get_center()
        _plate(g,card,PANEL,16)
        _lock(g,at+Vector2(0,-34),21,DIM)
        g._title("Season %02d"%(i+2),at.x,at.y+35,39,242,MUTED)
    var back=box(g,"home")
    _plate(g,back,GOLD)
    _chevron(g,back.get_center()-Vector2(107,0),-15,DARK)
    g._title("Garage",495,back.get_center().y,52,256,DARK)

func _stages(g):
    var mid=height(g)*.5
    g._stripes(52,mid-675,47,GOLD)
    g._title("Practice" if g.try_mode else "Season %02d"%Campaign.CURRENT,291,mid-675,72,344,MINT if g.try_mode else FG)
    _stars(g,Vector2(800,mid-675))
    for k in PAGES:
        var tab=box(g,"tab",k)
        var selected:bool=k==g.page
        var accent=MINT if g.try_mode else GOLD
        _plate(g,tab,accent if selected else PANEL,12.)
        var start=k*Campaign.PER_PAGE
        g._title("%02d – %02d"%[start+1,mini(start+Campaign.PER_PAGE,g.STAGES.size())],tab.get_center().x,tab.get_center().y,28,110,DARK if selected else MUTED)
    if image_page!=g.page:
        course_images.clear()
        image_page=g.page
    for i in range(g.page*Campaign.PER_PAGE,mini((g.page+1)*Campaign.PER_PAGE,g.STAGES.size())):
        if not course_images.has(i):
            course_images[i]=load("res://art/courses/%02d.png"%(i+1))
        var tile=box(g,"tile",i)
        var at=tile.get_center()
        var active:bool=g.try_mode or i<=g.unlocked
        var selected:bool=i==g.stage and active
        var tint:Color=MINT if g.try_mode else GOLD
        _plate(g,tile,Color("303949") if selected else (PANEL if active else Color("171c24")))
        var thumb=Rect2(tile.position,Vector2(276,132))
        g.draw_texture_rect(course_images[i],thumb,false)
        if not active:g.draw_rect(thumb,Color("0c122877"))
        _fade(g,Rect2(thumb.position+Vector2(0,74),Vector2(276,59)),Color(PANEL,0),Color("303949") if selected else (PANEL if active else Color("171c24")))
        _plate(g,Rect2(tile.position,Vector2(75,58)),tint if selected else Color("0d1016e8"),9)
        g._title("%02d"%(i+1),at.x-100,at.y-83,37,62,DARK if selected else FG)
        if g.best[i]>0:
            _plate(g,Rect2(at.x+14,at.y-104,116,41),Color("0d1016d8"),7)
            g._caption(g.SCORE_FONT,str(g.best[i]),at.x+72,at.y-83,20,110,FG)
        g._title(g.NAMES[i],at.x,at.y+34,36,248,FG if active else MUTED)
        if g.try_mode:g._title("%d km/h"%g.sim.LIMITS[i],at.x,at.y+78,29,202,MINT)
        elif active:
            for k in 3:g._star(at+Vector2((k-1)*43,78),16,k<g.medals[i])
        else:_lock(g,at+Vector2(0,75),14,DIM)
    for key in ["back","garage","practice"]:
        var r=box(g,key)
        var on:bool=key=="practice" and g.try_mode
        _plate(g,r,MINT if on else PANEL)
        var text:String=key
        if key=="garage" and g.phase_before_map==g.Mode.HOME and not g.practice:text="Seasons"
        if key=="practice":text="Practice ON" if on else "Practice OFF"
        g._title(text,r.get_center().x,r.get_center().y,42,r.size.x-29,DARK if on else FG)
