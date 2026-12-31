shader_type canvas_item;
render_mode blend_add, unshaded;
#include "res://filmic.gdshaderinc"
uniform float throttle;
uniform float clock;
void fragment() {
    // Two exhausts and a separable, analytic halo around each luminous core.
    vec2 p=UV-vec2(.5,.30);
    p.x=abs(p.x)-.102;
    p.x+=.009*sin(49.*p.y-37.*clock)*p.y;
    float trail=1.-smoothstep(-.04,.66,p.y);
    float b=exp(-dot(p*vec2(5.7,3.0),p*vec2(5.7,3.0)));
    float f=exp(-dot(p*vec2(13.,4.7),p*vec2(13.,4.7)));
    float extent=smoothstep(-.09,.01,p.y);
    float flame=extent*trail*exp(-95.*abs(p.x)/max(.18,trail));
    vec3 radiance=vec3(.036,.37,1.)*(.23*b+.37*f)+vec3(.45,1.8,5.)*flame;
    vec3 glow=sqrt(aces_fit(radiance*throttle));
    COLOR=vec4(glow,throttle*(.92+.08*sin(clock*41.)));
}
