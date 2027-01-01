// Both the road and the body use the track's world space. This keeps shadows
// on the same spot when the chase camera banks, zooms or shakes.
uniform sampler2D shade_map : filter_linear_mipmap,repeat_enable;
uniform float trees = 1.0;
uniform float sun_gain = 1.0;
float daylight_at(vec2 pos,float time_s) {
    vec2 uv=pos/1152.0;
    float cloud=texture(shade_map,uv*.44+vec2(time_s*.012,-time_s*.007)).r;
    float foliage=texture(shade_map,uv+vec2(.003,-.002)*sin(time_s*1.6+uv.y*4.)).g;
    return 1.0-sun_gain*(.145*smoothstep(.31,.77,cloud)+.285*trees*foliage);
}
