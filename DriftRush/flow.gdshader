shader_type canvas_item;
render_mode unshaded;
#include "res://filmic.gdshaderinc"
#include "res://daylight.gdshaderinc"
uniform vec2 tile_origin;
uniform float backfire;

uniform vec2 flow;
uniform float clock;
uniform vec4 light=vec4(1.);
uniform int detail=1;
uniform vec2 car_at;
uniform vec2 tail;
uniform float boost;
varying vec2 world;
void vertex(){world=(MODEL_MATRIX*vec4(VERTEX,0.,1.)).xy;}
void fragment(){
    vec2 uv=UV;
    vec4 c=texture(TEXTURE,uv);
    if(detail>0){
        float leaf=smoothstep(.055,.22,max(c.g-c.b,c.r-c.b)*smoothstep(.04,.20,c.g));
        vec2 windy=vec2(sin(clock*2.2+uv.y*133.+uv.x*24.),cos(uv.x*86.+1.9*clock));
        uv+=TEXTURE_PIXEL_SIZE*windy*vec2(1.38,.66)*leaf;
        float heat_power=max(boost,backfire);
        if(heat_power>.02){
            vec2 v=world-car_at;
            float x=dot(v,vec2(-tail.y,tail.x));
            float y=dot(v,tail);
            float heat=smoothstep(87.,144.,y)*(1.-smoothstep(200.,420.,y))*(1.-smoothstep(20.,79.,abs(x)));
            uv+=TEXTURE_PIXEL_SIZE*heat_power*heat*vec2(sin(y*.172-33.*clock)*4.1,cos(x*.32+27.*clock)*2.);
        }
        c=texture(TEXTURE,uv);
        float edge=smoothstep(.14,.51,abs(SCREEN_UV.x-.5));
        if(edge>.001 && dot(flow,flow)>.02){
            vec2 d=TEXTURE_PIXEL_SIZE*flow*edge*(1.+boost*.71);
            vec4 m=texture(TEXTURE,uv+d)+texture(TEXTURE,uv-d);
            if(detail==2){
                c=c*.30+.20*m+.105*(texture(TEXTURE,uv+2.*d)+texture(TEXTURE,uv-2.*d))+.045*(texture(TEXTURE,uv+3.*d)+texture(TEXTURE,uv-3.*d));
            }else{c=.48*c+.26*m;}
        }
        vec2 surface_pos=tile_origin+UV*vec2(4608.,8192.9);
        c.rgb*=daylight_at(surface_pos,clock);
    }
    vec3 graded=filmic(c.rgb)*light.rgb;
    if(light.r<.6)graded+=vec3(.035,.05,.083)+vec3(.063,.089,.108)*smoothstep(.67,1.,c.r);
    COLOR=vec4(graded,c.a);
}
