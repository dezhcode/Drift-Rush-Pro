extends SceneTree
# Bake porous road paint offline at 3x scale, with a pair of well-used racing lines.
func _initialize():
    var img=Image.create(918,180,false,Image.FORMAT_RGBA8)
    var rng=RandomNumberGenerator.new()
    rng.seed=2027
    var noise=FastNoiseLite.new()
    noise.frequency=.041
    for v in 180:
        for u in 918:
            var x=(u+.5)/3.-153.
            var y=(v+.5)/3.-30.
            var edge=absf(y)+rng.randf_range(-.39,.39)
            if edge>29.5:continue
            var dark=(floori(u/51.)+floori((v-13.5)/51.))%2!=0
            var base=Color("20242a") if dark else Color("fff9e9")
            if edge>=25.5:base=Color("323338") if edge<27. else Color("fff6df")
            var line=absf(absf(x-y*.055)-32.)
            var rubber=(1.-smoothstep(4.,15.,line))*(.19+.12*sin(x*2.7-y*.1))
            var grit=noise.get_noise_2d(u,v)*.14+rng.randf_range(-.09,.09)
            var hole=rng.randf()<.023+rubber*.13
            var dye=base*(.94+grit-rubber*.57)
            dye.a=clampf(.93+grit-rubber-(.63 if hole else .0),.1,.98)
            img.set_pixel(u,v,dye)
    quit(img.save_png("res://art/timing_stripe.png"))
