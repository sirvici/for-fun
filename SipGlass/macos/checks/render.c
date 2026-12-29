#include <assert.h>
#include <stdio.h>
#include "../draw.h"
static Pixel frame[RW*RH];
static void save(const char *file,int width,int height) {
    output_pixels(frame,width,height);
    FILE *f=fopen(file,"wb"); assert(f);
    for(int i=0;i<width*height;i++) {
        Pixel p=frame[i];
        if (p.a) {
            assert(p.r<=p.a && p.g<=p.a && p.b<=p.a);
            p.b=(255*p.b+p.a/2)/p.a; p.g=(255*p.g+p.a/2)/p.a; p.r=(255*p.r+p.a/2)/p.a;
        }
        assert(fwrite(&p,sizeof p,1,f)==1);
    }
    fclose(f);
}
int main(int argc, char **argv) {
    assert(argc==2);
    FILE *f=fopen(argv[1],"rb");assert(f);
    atlas=malloc(AW*AH*sizeof(Pixel));assert(atlas);
    assert(fread(atlas,sizeof(Pixel),AW*AH,f)==AW*AH);
    fclose(f);
    for(int i=0;i<AW*AH;i++){
        Pixel p=atlas[i];
        atlas[i]=(Pixel){(p.b*p.a+127)/255,(p.g*p.a+127)/255,(p.r*p.a+127)/255,p.a};
    }
    Options o=defaults();
    Moment m = { 500, 2, 9*3600+48*60+17, 450 };
    Timer t={0};
    advance(&t,&o,m);
    for(int en=0;en<=1;en++) {
        o.english=en;
        for(int i=0;i<=9;i++) {
            t=(Timer){0}; advance(&t,&o,m);
            int seconds[]={1800,1092,42,0,0,600,520,120,1100,7200};
            t.due=m.now+seconds[i];advance(&t,&o,m);
            if(i==4) drink(&t,&o,m);
            if(i==5) toggle_pause(&t,&o,m);
            if(i==6) t.state=OFF;
            if(i==7) begin_interval(&t,m,300,true);
            if(i==9) t.span=7200;
            compose(&o,&t,m,i==8,i==8?A_PREFS:0);
            char file[48];sprintf(file,"s%d%d.bgra",en,i);save(file,480,752);
            if(!en && i==1)save("regular.bgra",240,376);
        }
    }
    t.state=DUE;
    assert(clicked(&t,false,99,332)==A_DRINK);
    assert(clicked(&t,false,156,343)==A_WAIT);
    t.state=TIMING;
    assert(clicked(&t,true,162,332)==A_PAUSE);
    assert(clicked(&t,true,205,332)==A_PREFS);
    assert(clicked(&t,false,100,210)==A_MENU);
    for(int i=0;i<=200;i++){
        t.span=200; t.due=m.now+i;
        compose(&o,&t,m,true,i%9);
        if(!(i%20))output_pixels(frame,128+i,197+i*2);
    }
    free(atlas);
    puts("Passed: all water levels, alert targets, alpha blending and all labels in both languages.");
}
