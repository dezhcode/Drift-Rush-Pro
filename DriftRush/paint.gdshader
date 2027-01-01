shader_type canvas_item;
render_mode unshaded;
#include "res://filmic.gdshaderinc"
#include "res://daylight.gdshaderinc"
uniform sampler2D valley : filter_linear,repeat_disable;
uniform sampler2D next_plate : filter_linear_mipmap,repeat_disable;
uniform sampler2D surface_map : filter_linear_mipmap,repeat_disable;
uniform int detail;
uniform vec2 site;
uniform vec2 bearing;
uniform vec2 car_pos;
uniform vec2 body_lean;
uniform float blend_plate;
uniform float lamp_origin;
uniform vec4 light;
uniform float roof;
uniform float clock;
uniform float brake;
uniform float running_lights;
uniform vec4 shadow_frames;
vec2 plate_uv(float id,vec2 point){
    vec2 cell=vec2(mod(id,8.),floor(id/8.));
    return (cell+point)*vec2(.125,.25);
}
uniform vec2 deck_origin;
varying flat float deck;
varying flat float paint;
varying flat float silhouette;
void vertex(){
    deck=abs(TEXTURE_PIXEL_SIZE.x-1./2016.)<.000001 && abs(TEXTURE_PIXEL_SIZE.y-1./3584.)<.000001 ? 1.:0.;
    paint=abs(TEXTURE_PIXEL_SIZE.x-1./288.)<.000001 && abs(TEXTURE_PIXEL_SIZE.y-1./498.)<.000001 ? 1.:0.;
    silhouette=abs(TEXTURE_PIXEL_SIZE.x-1./1408.)<.000001 && abs(TEXTURE_PIXEL_SIZE.y-1./880.)<.000001 ? 1.:0.;
}
void fragment(){
    if(deck>.5){
        vec2 pos=deck_origin+UV*vec2(4608.,8192.9);
        vec3 c=COLOR.rgb;
        if(detail>0)c*=daylight_at(pos,clock);
        vec3 graded=filmic(c)*light.rgb;
        if(light.r<.6)graded+=vec3(.035,.05,.083)+vec3(.063,.089,.108)*smoothstep(.67,1.,c.r);
        COLOR.rgb=graded;
    }else if(silhouette>.5){
        // Each cell has its own transparent border. The two projections
        // overlap continuously through a drift, even across the 31/0 seam.
        vec3 a=texture(TEXTURE,plate_uv(shadow_frames.x,UV)).rgb;
        vec3 b=texture(TEXTURE,plate_uv(shadow_frames.y,UV)).rgb;
        vec3 coverage=mix(a,b,shadow_frames.z);
        float projected=mix(coverage.r,coverage.g,shadow_frames.w);
        float sun=.39*sun_gain*(1.-roof);
        if(detail>0 && sun>.05){
            vec2 pos=car_pos+mat2(bearing,vec2(-bearing.y,bearing.x))*((UV-.5)*vec2(264.,330.));
            // Already shaded road receives less direct shadow under leaves and clouds.
            sun*=clamp(1.-1.72*(1.-daylight_at(pos,clock)),.28,1.);
        }
        float ambient=coverage.b*mix(.52,.38,roof);
        float opacity=ambient+(1.-ambient)*projected*sun;
        vec3 hue=mix(vec3(.036,.043,.066),vec3(.018,.029,.053),roof);
        COLOR=vec4(hue,opacity);
    }else if(paint>.5 && COLOR.a>.005){
        vec2 p=UV-.5;
        mat2 spin=mat2(bearing,vec2(-bearing.y,bearing.x));
        vec2 pos=car_pos+spin*(p*vec2(129.,223.));
        vec3 base=COLOR.rgb;
        if(detail>0)base=mix(base,texture(next_plate,UV).rgb,blend_plate);
        vec3 col=filmic(base);
        vec3 guide=texture(surface_map,UV).rgb;
        float glass=smoothstep(.83,.96,guide.b);
        float enamel=1.-smoothstep(.085,.16,abs(guide.b-.66));
        float stop=(1.-smoothstep(.06,.13,abs(guide.b-.34)))*smoothstep(.53,.60,UV.y);
        vec2 n=guide.rg*2.-1.+body_lean;
        float open_air=1.-roof;
        float daylight=detail>0 ? daylight_at(pos,clock) : 1.;
        float strip=abs(fract((-pos.y-lamp_origin)/169.+.5)-.5);
        float ceiling=roof*(1.-smoothstep(.025,.27,strip));
        if(detail>0){
            vec2 lookup=spin*(n*vec2(.66,.38)+p*vec2(.76,.52));
            vec2 reflected=site+lookup*vec2(.31,.14);
            vec3 env=texture(valley,reflected).rgb;
            if(detail==2)env=mix(env,texture(valley,reflected+vec2(.019,.009)).rgb,.32);
            float horizon=sin(10.*lookup.x-6.*lookup.y+site.y*27.+site.x*13.);
            float flare=pow(max(0.,horizon),14.);
            float fresnel=clamp(dot(n,n)*1.24+.12,.11,1.);
            vec3 sky=mix(vec3(.045,.109,.197),vec3(.39,.65,.88),.5+.5*lookup.y);
            vec3 reflection=.52*env+.53*sky+vec3(.44,.55,.69)*flare;
            reflection=mix(reflection,vec3(.04,.11,.21)+vec3(.39,.78,1.)*ceiling,roof);
            col=mix(col,reflection,.71*glass);
            col+=(.08*env+vec3(.43,.49,.59)*flare)*enamel*(.20+.80*fresnel)*open_air;
        }
        col*=mix(vec3(1.),light.rgb,.54)*mix(daylight,.71,roof);
        col+=ceiling*(.15+.24*glass+.16*enamel)*vec3(.47,.81,1.);
        // Preserve the swept guide and both lenses, including their dark gaps.
        // The beam and its bloom are aligned to these same projected pixels.
        vec2 lamp_uv=vec2(abs(p.x),p.y)*vec2(288.,498.);
        if(lamp_uv.y < -165. && lamp_uv.y > -214. && abs(lamp_uv.x-69.)<22.){
            float diode=smoothstep(.57,.94,min(base.r,min(base.g,base.b)));
            col=mix(col,vec3(.94,.98,1.),diode*running_lights);
        }
        float tail=stop*smoothstep(.72,.80,UV.y);
        col+=tail*vec3(.41,.013,.004)*running_lights;
        col+=stop*vec3(.73,.079,.014)*brake;
        COLOR.rgb=col;

    }
}
