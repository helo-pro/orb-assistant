#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 resolution;
    float pad;
    float corner;
    float spread;
    float phase;
} u;
const float PI = 3.14159265359;

// Arc length of the nearest point on the same rounded path used by the Canvas.
float nearestLength(vec2 p, vec2 h, float r) {
    float a=2.0*(h.x-r), b=2.0*(h.y-r), q=PI*r*.5;
    vec2 v=abs(p)-(h-vec2(r));
    if (v.x>0.0 && v.y>0.0) {
        float ang=atan(v.y,v.x);
        if (p.x>=0.0 && p.y<0.0) return a + (PI*.5-ang)*r;
        if (p.x>=0.0 && p.y>=0.0) return a+q+b+ang*r;
        if (p.x<0.0 && p.y>=0.0) return 2.0*a+2.0*q+b+(PI*.5-ang)*r;
        return 2.0*a+3.0*q+2.0*b+ang*r;
    }
    if (v.x>v.y) {
        if (p.x>=0.0) return a+q+(p.y+h.y-r);
        return 2.0*a+3.0*q+b+(h.y-r-p.y);
    }
    if (p.y<0.0) return p.x+h.x-r;
    return a+2.0*q+b+(h.x-r-p.x);
}
vec2 pathPoint(float d, vec2 h, float r) {
    float a=2.0*(h.x-r), b=2.0*(h.y-r), q=PI*r*.5;
    if (d<a) return vec2(-h.x+r+d,-h.y);
    d-=a;
    if (d<q) { float v=-PI*.5+d/r; return vec2(h.x-r,-h.y+r)+r*vec2(cos(v),sin(v)); }
    d-=q;
    if (d<b) return vec2(h.x,-h.y+r+d);
    d-=b;
    if (d<q) { float v=d/r; return vec2(h.x-r,h.y-r)+r*vec2(cos(v),sin(v)); }
    d-=q;
    if (d<a) return vec2(h.x-r-d,h.y);
    d-=a;
    if (d<q) { float v=PI*.5+d/r; return vec2(-h.x+r,h.y-r)+r*vec2(cos(v),sin(v)); }
    d-=q;
    if (d<b) return vec2(-h.x,h.y-r-d);
    d-=b;
    float v=PI+d/max(r,.001);
    return vec2(-h.x+r,-h.y+r)+r*vec2(cos(v),sin(v));
}
vec3 palette(float t) {
    float v=fract(t)*6.0;
    vec3 a; vec3 b;
    if(v<1.0){a=vec3(77,119,255);b=vec3(115,100,255);}
    else if(v<2.0){a=vec3(115,100,255);b=vec3(198,85,248);}
    else if(v<3.0){a=vec3(198,85,248);b=vec3(255,95,171);}
    else if(v<4.0){a=vec3(255,95,171);b=vec3(224,110,230);}
    else if(v<5.0){a=vec3(224,110,230);b=vec3(103,126,255);}
    else {a=vec3(103,126,255);b=vec3(77,119,255);}
    return mix(a,b,fract(v))/255.0;
}
float falloff(float x) {
    if(x>=1.0) return 0.0;
    if(x<.28) return mix(.12,.085,x/.28);
    if(x<.62) return mix(.085,.032,(x-.28)/.34);
    return mix(.032,0.0,(x-.62)/.38);
}
void main() {
    vec2 size=max(u.resolution,vec2(1.0));
    vec2 h=size*.5-u.pad;
    if(min(h.x,h.y)<=0.0){fragColor=vec4(0);return;}
    float r=clamp(u.corner<0.0?h.y:u.corner,.001,min(h.x,h.y));
    vec2 p=(qt_TexCoord0-.5)*size;
    vec2 q=abs(p)-(h-r);
    float sdf=length(max(q,vec2(0)))+min(max(q.x,q.y),0.0)-r;
    if(abs(sdf)>u.spread*1.05){fragColor=vec4(0);return;}
    float perimeter=4.0*(h.x+h.y-2.0*r)+2.0*PI*r;
    float count=max(48.0,ceil(perimeter/7.0));
    float center=nearestLength(p,h,r)/perimeter*count;
    float stepLen=perimeter/count;
    int reach=int(min(24.0,ceil(u.spread/stepLen)+3.0));
    vec4 acc=vec4(0);
    // Composite only the nearby Canvas gradient stamps.
    for(int j=-24;j<=24;j++){
        if(j < -reach || j > reach) continue;
        float index=mod(floor(center)+float(j)+count,count);
        float t=index/count;
        vec2 at=pathPoint(t*perimeter,h,r);
        float radius=u.spread*(.86+.14*sin(t*6.0*PI+u.phase));
        float a=falloff(length(p-at)/radius);
        float drift=u.phase/(2.0*PI)+.10*sin(t*4.0*PI-u.phase);
        vec3 col=palette(t+drift);
        acc=vec4(col*a,a)+acc*(1.0-a);
    }
    fragColor=acc*u.qt_Opacity;
}
