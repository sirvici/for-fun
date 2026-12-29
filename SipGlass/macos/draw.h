#ifndef SIP_DRAW_H
#define SIP_DRAW_H
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include "model.h"
#include "atlas.h"

enum { CW=240, CH=376, RW=CW*ZOOM, RH=CH*ZOOM };
enum Action { A_NONE, A_MENU, A_DRINK, A_WAIT, A_PAUSE, A_PREFS, A_HIDE, A_QUIT,
              A_SMALL, A_MEDIUM, A_LARGE, A_TEST, A_SHOW };
/* Both the atlas and the image context contain premultiplied BGRA pixels. */
typedef struct { uint8_t b,g,r,a; } Pixel;
static Pixel *atlas;
static Pixel scene[RH][RW];

static inline Pixel over(Pixel a, Pixel b) {
    if (!a.a) return b;
    if (a.a==255 || !b.a) return a;
    int inv=255-a.a;
    return (Pixel){a.b+(b.b*inv+127)/255,a.g+(b.g*inv+127)/255,
                   a.r+(b.r*inv+127)/255,a.a+(b.a*inv+127)/255};
}
static inline int clamp_int(int x, int lo, int hi) { return x<lo ? lo : x>hi ? hi : x; }
/* x, y, width and skip are in supersampled pixels. */
static void paint(int index, int x, int y, int width, int skip) {
    struct Bound r=tiles[index];
    int h=r.h*ZOOM, w=r.w*ZOOM;
    int l=x<0?-x:0, last=(x+width>RW)?RW-x:width;
    if (width<=0 || l>=last) return;
    for(int j=skip;j<h && j+y<RH;j++){
        if(j+y<0)continue;
        Pixel *src=atlas+(r.y*ZOOM+j)*AW+r.x*ZOOM;
        Pixel *dst=scene[j+y];
        if (width==w) {
            for (int i=l;i<last;i++) dst[x+i]=over(src[i],dst[x+i]);
        } else {
            for (int i=l;i<last;i++) dst[x+i]=over(src[i*w/width],dst[x+i]);
        }
    }
}
static void tile(int index,int x,int y) {
    paint(index,x*ZOOM,y*ZOOM,tiles[index].w*ZOOM,0);
}
static void center(int index,int x,int y) {
    tile(index,x-tiles[index].w/2,y-tiles[index].h/2);
}
static void show_number(int first,int x,int y,int n,bool small,int slots) {
    int width = small?8:17;
    int dx = x+(slots-1)*width/2;
    for(int i=0;i<slots;i++,n/=10,dx-=width) center(first+n%10, dx,y);
}
static void show_time(int index,int x,int y,int val,bool small) {
    int left = val/60, right = val%60, step=small?8:17;
    int n=left<100?2:3;
    int gap=small?2:5;
    x+=n==3?step/2:0;
    center(index+10,x,y);
    show_number(index,x-step-gap-(n-2)*step/2,y,left,small,n);
    show_number(index,x+step+gap,y,right,small,2);
}
static bool has_controls(const Timer *t, bool hover) {
    return hover || t->state==DUE || t->state==PAUSED;
}
static int clicked(const Timer *t, bool hover, int x, int y) {
    if (x<0 || y<0 || x>=CW || y>=CH) return A_NONE;
    if (has_controls(t,hover) && y>=308 && y<=360 && x>=10 && x<=230) {
        if (t->state==DUE) return x<118?A_DRINK:A_WAIT;
        if (t->state==OFF) return A_PREFS;
        if (x<139) return A_DRINK;
        if (x<183) return A_PAUSE;
        return A_PREFS;
    }
    return A_MENU;
}
static void tint(int cx,int cy,int width,int height,Pixel color){
    int radius=height*ZOOM/2, half=(width-height)*ZOOM/2;
    for(int i=-radius; i<=radius;i++){
        for(int j=-half-radius;j<=half+radius;j++){
            int k=abs(j)-half;
            if(k>0 && k*k+i*i>radius*radius) continue;
            Pixel *p=&scene[cy*ZOOM+i][cx*ZOOM+j]; *p=over(color,*p);
        }
    }
}
static void compose(const Options *o,const Timer *t,Moment m,bool hover,int hot) {
    bool alert=t->state==DUE;
    int n=remaining(t,m);
    int line=344*ZOOM;
    if (t->state==OFF) line=252*ZOOM;
    else if(n>0 && t->span>0) line-=clamp_int((n*224*ZOOM)/t->span,0,224*ZOOM);
    memset(scene,0,sizeof(scene));
    tile(S_GLASS,0,0);
    if (line<342*ZOOM) {
        paint(S_WATER,0,100*ZOOM,208*ZOOM,line-100*ZOOM);
        int wide=152*ZOOM-((line-100*ZOOM)*136/1000);
        paint(S_SURFACE,104*ZOOM-wide/2,line-9*ZOOM,wide,0);
    }
    paint(S_ICE,44*ZOOM,clamp_int(line-17*ZOOM,101*ZOOM,245*ZOOM),120*ZOOM,0);
    tile(S_FRONT,0,86);
    tile(S_BUBBLE,0,0);
    const int small=S_SMALL_0, titleY=35, captionY=60;
    if (alert) {
        center(S_URGENT,94,titleY);
        center(S_REMIND,151,titleY);
        center(S_INVITE,151,captionY);
    } else if (t->state==OFF) {
        center(S_MOON,94,titleY);
        center(S_REST,151,titleY);
        show_time(small,121,captionY,o->start,true);
        center(small+11,151,captionY);
        show_time(small,181,captionY,o->end,true);
    } else if (t->state==PAUSED) {
        center(S_HELD,94,titleY);
        center(S_PAUSED,151,titleY);
        show_time(small,151,captionY,n,true);
    } else if (t->thanks>m.now) {
        center(S_SUCCESS,94,titleY);
        center(S_SAVED,151,titleY);
        int digits=t->drinks>=100?3:t->drinks>=10?2:1;
        center(S_COUNT,146-digits*4,captionY);
        show_number(small,173,captionY,t->drinks,true,digits);
    } else {
        int num=n<=60?S_RED_0:S_NUM_0;
        center(n<=60?S_URGENT:S_DROP,n>=6000?89:94,titleY);
        show_time(num,151,titleY,n,false);
        if(t->snoozed) center(S_SNOOZING,151,captionY);
        else {
            center(S_TIME,128,captionY);
            show_time(small,175,captionY,((m.time+n)/60)%1440,true);
        }
    }
    if(has_controls(t,hover)) {
        int panel=alert?S_LATER:t->state==PAUSED?S_RESUMING:t->state==OFF?S_OPTIONS:S_ACTIONS;
        tile(panel,0,294);
        if(t->state==OFF) center(S_HOURS,105,334);
        else {
            center(S_LOG,alert?78:88,334);
            if(alert) center(S_WAIT,183,334);
        }
        Pixel light={35,35,35,35}, wash={25,16,0,26};
        if(hot==A_DRINK) tint(alert?66:76,334,alert?100:120,40,light);
        if(hot==A_WAIT) tint(172,334,104,40,wash);
        if(hot==A_PREFS) tint(204,334,36,36,wash);
        if(hot==A_PAUSE) tint(162,334,36,36,wash);
    }
}
/* Nine evenly distributed samples preserve thin edges on scaled monitors. */
static void output_pixels(Pixel *dst,int width,int height) {
    if(width==RW && height==RH){memcpy(dst,scene,sizeof scene);return;}
    int xmap[RW*3];
    for (int x=0;x<width*3;x++) xmap[x]=(x*2+1)*RW/(width*6);
    for (int y=0;y<height;y++) {
        Pixel *rows[3];
        for(int k=0;k<3;k++) rows[k]=scene[(6*y+2*k+1)*RH/(6*height)];
        for(int x=0;x<width;x++) {
            int r=4,g=4,b=4,a=4;
            for(int j=0;j<3;j++)for(int k=0;k<3;k++){
                Pixel p=rows[j][xmap[3*x+k]];
                r+=p.r; g+=p.g; b+=p.b; a+=p.a;
            }
            *dst++=(Pixel){b/9,g/9,r/9,a/9};
        }
    }
}
#endif
