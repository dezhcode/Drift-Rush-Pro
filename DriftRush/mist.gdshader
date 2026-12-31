shader_type canvas_item;
render_mode unshaded;
uniform float density;
void fragment(){
    vec3 a=texture(TEXTURE,UV).rgb;
    vec2 d=TEXTURE_PIXEL_SIZE*1.45;
    a+=texture(TEXTURE,UV+d).rgb+texture(TEXTURE,UV-d).rgb;
    a+=texture(TEXTURE,UV+vec2(-d.x,d.y)).rgb+texture(TEXTURE,UV+vec2(d.x,-d.y)).rgb;
    a*=.2;
    float fade=1.-smoothstep(.22,.5,length(UV-.5));
    COLOR=vec4(a*vec3(1.08,1.06,1.05),density*fade*smoothstep(.16,.81,a.r));
}
