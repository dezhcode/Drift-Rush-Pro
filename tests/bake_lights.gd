extends SceneTree
# One lamp in local space. The narrow end sits at the projector lens.
func _initialize():
    var img=Image.create_empty(192,384,false,Image.FORMAT_RGBA8)
    for y in 384:
        var t=1.-float(y)/383.
        var fade=(1.-smoothstep(.41,1.,t))*smoothstep(0.,.042,t)
        for x in 192:
            var u=absf(float(x)/191.*2.-1.)
            var r=u/(.085+.93*t)
            var wash=(1.-smoothstep(.35,1.08,r))*(.60-.21*t)
            var focus=.49*exp(-r*r*5.2)*exp(-t*1.14)
            var edge=1.-smoothstep(.85,1.,u)
            var a=clampf((wash+focus)*fade*edge,0.,1.)
            img.set_pixel(x,y,Color(.99-.29*t,.985-.118*t,1.,a))
    quit(img.save_png("res://art/low_beam.png"))
