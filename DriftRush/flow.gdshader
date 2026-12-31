shader_type canvas_item;
render_mode unshaded;
#include "res://filmic.gdshaderinc"
uniform bool gorge=false;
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
        if(boost>.02){
            vec2 v=world-car_at;
            float x=dot(v,vec2(-tail.y,tail.x));
            float y=dot(v,tail);
            float heat=smoothstep(87.,144.,y)*(1.-smoothstep(200.,420.,y))*(1.-smoothstep(20.,79.,abs(x)));
            uv+=TEXTURE_PIXEL_SIZE*boost*heat*vec2(sin(y*.172-33.*clock)*4.1,cos(x*.32+27.*clock)*2.);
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
        float cover=sin(world.x*.004+world.y*.003+clock*.31)+.41*cos(world.y*.007-clock*.4)+.3*sin(world.x*.011+clock*.19);
        c.rgb*=1.-.145*smoothstep(.3,1.56,cover);
    }
    vec3 graded=filmic(c.rgb)*light.rgb;
    if(light.r<.6)graded+=vec3(.035,.05,.083)+vec3(.063,.089,.108)*smoothstep(.67,1.,c.r);
    if(gorge){
        vec2 xy=vec2((UV.x-.5)*3200.+1274.26,(1.-UV.y)*7168.);
        float rocky=sin(xy.y*.023)*24.+13.*cos(xy.y*.069)+5.*sin(xy.y*.146);
        float d=xy.x-749.-rocky-0.00078*pow(max(abs(xy.y-1460.)-659.,0.),2.);
        float blend=smoothstep(-11.,12.,d)*(1.-smoothstep(793.,979.,abs(xy.y-1460.)));
        float shelf=sin(xy.y*.031+d*.009)+.32*sin(xy.y*.117+d*.046);
        float grain=fract(sin(dot(floor(xy*.29),vec2(17.32,43.11)))*781.15);
        vec3 bank=mix(vec3(.19,.24,.32),vec3(.51,.59,.65),.44+.21*shelf+.13*grain);
        bank*=.87+.18*sin(d*.076+shelf*.88)+.15*fract(d*.013+shelf*.12);
        bank=mix(bank,vec3(.89,.94,1.),1.-smoothstep(0.,28.,d+shelf*14.));
        vec3 water=mix(vec3(.06,.25,.35),vec3(.074,.58,.61),.38+.19*shelf+.13*grain);
        water+=.22*smoothstep(.84,1.,sin(xy.y*.076+sin(d*.033)+clock*1.5))*(.25+.6*grain);
        float edge=d-152.-shelf*27.;
        water+=.43*(1.-smoothstep(3.,28.,abs(edge)));
        bank=mix(bank,water,smoothstep(-7.,9.,edge));
        graded=mix(graded,bank*light.rgb,blend);
    }
    COLOR=vec4(graded,c.a);
}
