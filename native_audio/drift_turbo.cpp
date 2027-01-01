#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/godot.hpp>
#include <godot_cpp/variant/packed_vector2_array.hpp>
#include <godot_cpp/variant/utility_functions.hpp>
#include <godot_cpp/variant/string.hpp>
#include <revforge.h>
#include <vector>
#include <algorithm>
#include <cmath>
using namespace godot;
class DriftTurbo : public RefCounted {
 GDCLASS(DriftTurbo,RefCounted)
 revforge_sound* s=nullptr;
 int sr=32000;
 std::vector<float> L,R;
 float lowL=0,lowR=0,dcL=0,dcR=0;
protected:
 static void _bind_methods(){
 ClassDB::bind_method(D_METHOD("configure","json","rate"),&DriftTurbo::configure);
 ClassDB::bind_method(D_METHOD("pop_count"),&DriftTurbo::pop_count);
 ClassDB::bind_method(D_METHOD("render_block","rpm","throttle","load","boost","gear","speed","cut","time_s","frames"),&DriftTurbo::render_block);
 }
public:
 ~DriftTurbo(){if(s)revforge_sound_destroy(s);}
 bool configure(const String& json,int rate){
 if(s){revforge_sound_destroy(s);s=nullptr;}
 sr=rate; revforge_error e{}; CharString utf=json.utf8();
 s=revforge_sound_create_json(utf.get_data(),utf.length(),sr,&e);
 if(!s){UtilityFunctions::push_error(String("Revforge: ")+String(e.message));return false;}
 static const float gains[]={1.7f,.58f,.78f,.18f,.24f,0.f,0.f};
 for(int i=0;i<7;i++)revforge_sound_set_mix(s,i,gains[i]);
 revforge_sound_set_volume(s,.72f);
 revforge_sound_set_listener(s,REVFORGE_LISTENER_OUTSIDE);
 revforge_sound_set_perspective(s,.15f);
 return true;
 }
 int pop_count() const { return s ? int(revforge_sound_pops(s,nullptr)) : 0; }
 PackedVector2Array render_block(double rpm,double throttle,double load,double boost,int gear,double speed,bool cut,double time_s,int frames){
 PackedVector2Array out;
 frames=std::clamp(frames,0,4096);out.resize(frames);
 if(!s||frames==0)return out;
 revforge_sound_input in{};in.size=sizeof(in);in.flags=cut?REVFORGE_INPUT_CUT:0;in.time_s=time_s;
 in.rpm=std::clamp(float(rpm),800.f,8200.f);in.throttle=std::clamp(float(throttle),0.f,1.f);in.load=std::clamp(float(load),0.f,1.f);
 in.boost=std::clamp(float(boost),0.f,1.f);in.gear=gear;in.clutch=cut ? .08f : 1.f;in.speed_ms=float(speed);in.wheel_slip_ms=0;
 if(revforge_sound_set_input(s,&in)!=REVFORGE_OK)return out;
 L.resize(frames);R.resize(frames);
 revforge_sound_render(s,L.data(),R.data(),frames);
 Vector2* d=out.ptrw();
 // gentle noise shelf and a dc-blocker; no artificial bed and no audio-file repeat.
 float a=1.f-std::exp(-2.f*3.14159265f*600.f/sr);
 float b=1.f-std::exp(-2.f*3.14159265f*32.f/sr);
 for(int i=0;i<frames;i++){
   dcL+=b*(L[i]-dcL);dcR+=b*(R[i]-dcR);
   float l=L[i]-dcL,r=R[i]-dcR;
   lowL+=a*(l-lowL);lowR+=a*(r-lowR);
   l=l+0.20f*lowL;r=r+0.20f*lowR;
   d[i]=Vector2(std::tanh(1.05f*l),std::tanh(1.05f*r));
 }
 return out;
 }
};
void initialize(ModuleInitializationLevel l){if(l==MODULE_INITIALIZATION_LEVEL_SCENE)ClassDB::register_class<DriftTurbo>();}
void uninitialize(ModuleInitializationLevel l){(void)l;}
extern "C" GDExtensionBool GDE_EXPORT drift_turbo_init(GDExtensionInterfaceGetProcAddress get_proc,GDExtensionClassLibraryPtr library,GDExtensionInitialization* init){
 GDExtensionBinding::InitObject io(get_proc,library,init);
 io.register_initializer(initialize);io.register_terminator(uninitialize);io.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);return io.init();
}
