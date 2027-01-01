extends SceneTree
# Bake tileable cloud and canopy coverage. The shaders share world coordinates.
func _initialize():
    var sky=FastNoiseLite.new()
    sky.seed=7207
    sky.frequency=.006
    sky.fractal_octaves=3
    var bough=FastNoiseLite.new()
    bough.seed=321
    bough.frequency=.018
    bough.fractal_octaves=3
    var leaf=FastNoiseLite.new()
    leaf.frequency=.16
    leaf.seed=401
    leaf.fractal_octaves=2
    var clouds=sky.get_seamless_image(512,512,false,false,.35)
    var canopy=bough.get_seamless_image(512,512,false,false,.35)
    var leaves=leaf.get_seamless_image(512,512,false,false,.35)
    var sheet=Image.create_empty(512,512,false,Image.FORMAT_RGB8)
    for x in 512:
        for y in 512:
            var l=leaves.get_pixel(x,y).r
            var c=canopy.get_pixel(x,y).r
            var shade=smoothstep(.55,.70,c+.24*(l-.45))*(.25+.75*smoothstep(.23,.65,l))
            sheet.set_pixel(x,y,Color(clouds.get_pixel(x,y).r,shade,l))
    var err=sheet.save_png("res://art/dapple.png")
    var tire=Image.create_empty(32,128,false,Image.FORMAT_RGBA8)
    var rng=RandomNumberGenerator.new()
    rng.seed=407
    for x in 32:
        for y in 128:
            var edge=smoothstep(0.,3.2,minf(x,31-x))
            var ribs=.42 if x in [6,7,15,16,24,25] else 1.
            var groove=.6 if posmod(y+absi(x-16),16)<3 else 1.
            var shade=rng.randf_range(.65,1.)*edge*ribs*groove
            tire.set_pixel(x,y,Color(1,1,1,shade))
    var ok=tire.save_png("res://art/tread.png")
    quit(0 if err==OK and ok==OK else 1)
