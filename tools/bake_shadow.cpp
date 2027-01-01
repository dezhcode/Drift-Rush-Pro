// Off-line area-light integration on the 07 mesh. No ray tracing at run time.
// Project each triangle onto the road and evaluate the union for each light
// sample before accumulating. Overlapping panels therefore cannot darken twice.
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <fstream>
#include <iostream>
#include <vector>
using namespace std;
constexpr int W=176,H=220,N=W*H,FRAMES=32,COLS=8,A=W*COLS,B=H*(FRAMES/COLS);
constexpr float PI=3.14159265359f, SCALE=(223.f/212.f)/1.5f;
struct Point {float x,y,z;};
struct Triangle {Point v[3];};
using Plate = array<float,N>;
using Bin = array<uint8_t,N>;
vector<Triangle> mesh;
vector<uint8_t> rgb(A*B*3);

static void expose(Bin& dst,float dx,float dy){
    dst.fill(0);
    for(const auto& t:mesh){
        float x[3],y[3];
        for(int i=0;i<3;i++){
            const auto v=t.v[i];
            x[i]=(v.x+dx*v.z)*SCALE+W*.5f-.5f;
            y[i]=(-v.y+dy*v.z)*SCALE*.9781476f+H*.5f-.5f;
        }
        int lo=max(0,(int)ceil(min({y[0],y[1],y[2]})));
        int hi=min(H-1,(int)floor(max({y[0],y[1],y[2]})));
        for(int j=lo;j<=hi;j++){
            float l=W,r=-1;
            for(int i=0;i<3;i++){
                int k=(i+1)%3;
                if((y[i]>j)==(y[k]>j))continue;
                float px=x[i]+(x[k]-x[i])*(j-y[i])/(y[k]-y[i]);
                l=min(l,px);r=max(r,px);
            }
            int a=max(0,int(ceil(l))), b=min(W-1,int(floor(r)));
            if(b>=a)fill(dst.begin()+j*W+a,dst.begin()+j*W+b+1,uint8_t(1));
        }
    }
}
static void soften(Plate& data,int r) {
    Plate tmp{};
    // Three separable kernels suppress residual sampling noise.
    for(int pass=0;pass<3;pass++){
        for(int y=0;y<H;y++){
            float sum=0;
            for(int x=-r;x<W;x++){
                if(x+r<W)sum+=data[y*W+x+r];
                if(x-r-1>=0)sum-=data[y*W+x-r-1];
                if(x>=0)tmp[y*W+x]=sum/(2*r+1);
            }
        }
        for(int x=0;x<W;x++){
            float sum=0;
            for(int y=-r;y<H;y++){
                if(y+r<H)sum+=tmp[(y+r)*W+x];
                if(y-r-1>=0)sum-=tmp[(y-r-1)*W+x];
                if(y>=0)data[y*W+x]=sum/(2*r+1);
            }
        }
    }
}
static Plate bake(float length,float angle,float sigma,int samples,int softness){
    Bin mask{};
    Plate plate{};
    for(int i=0;i<samples;i++){
        float r=sqrtf(-2.f*logf(1.f-(i+.5f)*.986f/samples))*sigma;
        float a=i*2.39996323f;
        expose(mask,length*cosf(angle)+r*cosf(a),length*sinf(angle)+r*sinf(a));
        for(int j=0;j<N;j++)plate[j]+=float(mask[j])/samples;
    }
    soften(plate,softness);
    return plate;
}
int main(int argc,char** argv){
    if(argc!=3)return 1;
    ifstream input(argv[1],ios::binary);
    Triangle t;
    while(input.read((char*)&t,sizeof t))mesh.push_back(t);
    if(mesh.size()<300)return 2;
    const auto ao=bake(0,0,.81f,384,3);
    #pragma omp parallel for schedule(dynamic)
    for(int k=0;k<FRAMES;k++){
        float theta=k*2*PI/FRAMES;
        const auto high=bake(.805f,theta,.293f,128,3);
        const auto low=bake(1.19f,theta,.345f,128,3);
        for(int y=0;y<H;y++)for(int x=0;x<W;x++){
            int p=y*W+x;
            int dest=((y+k/COLS*H)*A+x+k%COLS*W)*3;
            float border=clamp((min({x,W-x-1,y,H-y-1})-2.f)/8.f,0.f,1.f);
            border=border*border*(3.f-2.f*border);
            for(int c=0;c<3;c++){
                float value=c==0?high[p]:c==1?low[p]:ao[p];
                rgb[dest+c]=uint8_t(roundf(clamp(value*border,0.f,1.f)*255.f));
            }
        }
    }
    ofstream out(argv[2],ios::binary);
    out<<"P6\n"<<A<<" "<<B<<"\n255\n";
    out.write((char*)rgb.data(),rgb.size());
    return out.good()?0:3;
}
