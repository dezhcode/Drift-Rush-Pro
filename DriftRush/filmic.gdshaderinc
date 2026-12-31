// ACES fitted curve. Work in approximate linear light in Compatibility renderer.
vec3 aces_fit(vec3 value){
    vec3 x=max(value,vec3(0.));
    return clamp(x*(2.51*x+.03)/(x*(2.43*x+.59)+.14),vec3(0.),vec3(1.));
}
vec3 filmic(vec3 srgb){
    vec3 linear=srgb*srgb;
    vec3 mapped=aces_fit(linear*.88);
    return sqrt(mix(linear,mapped,.59));
}
