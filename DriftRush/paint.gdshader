shader_type canvas_item;
render_mode unshaded;
#include "res://filmic.gdshaderinc"
uniform sampler2D valley:filter_linear,repeat_disable;
uniform int detail;
uniform vec2 site;
uniform vec2 bearing;
uniform vec4 light;
uniform float roof;
uniform float clock;
varying flat float paint;
void vertex(){
    paint=abs(TEXTURE_PIXEL_SIZE.x-1./184.)<.000001 && abs(TEXTURE_PIXEL_SIZE.y-1./318.)<.000001 ? 1.:0.;
}
void fragment(){
    if(paint>.5 && COLOR.a>.01 && COLOR.r>.05){
        vec3 col=filmic(COLOR.rgb);
        vec2 p=UV-.5;
        float glass=(1.-smoothstep(.195,.225,abs(p.x)))*float((abs(UV.y-.34)<.053)||(abs(UV.y-.671)<.061));
        if(detail>0){
            vec2 uv=p*vec2(1.8,1.2);
            uv.x+=sign(p.x)*.18+sin(7.*p.x)*.14;
            vec2 spin=mat2(bearing,vec2(-bearing.y,bearing.x))*uv;
            vec3 env=texture(valley,site+spin*vec2(.29,.13)).rgb;
            if(detail==2)env=mix(env,texture(valley,site+spin*vec2(.24,.19)).rgb,.31);
            float flare=pow(max(0.,cos(13.*p.x-4.*p.y+bearing.y*3.+clock*.81)),18.);
            vec3 reflection=mix(vec3(.11,.22,.33)+.72*env*light.rgb,vec3(.055,.19,.36)+vec3(.25,.63,.8)*flare,roof);
            col=mix(col,reflection,.53*glass);
            col+=smoothstep(.12,.58,col.r-col.b)*(.069*env+vec3(.18,.21,.25)*flare)*smoothstep(.06,.35,abs(p.x));
        }
        COLOR.rgb=col*mix(vec3(1.),light.rgb,.32);
    }
}
