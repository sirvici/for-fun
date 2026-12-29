#ifndef SIP_DESKTOP_H
#define SIP_DESKTOP_H
#include <time.h>
#include "draw.h"

static Moment from_local_time(const struct tm *local,int64_t secs) {
    int y=local->tm_year+1899;
    int day=y*365+y/4-y/100+y/400+local->tm_yday+1;
    return (Moment){day, local->tm_wday,local->tm_hour*3600+local->tm_min*60+local->tm_sec,secs};
}
static Moment current_moment(void) {
    time_t wall=time(NULL);
    struct tm local;
    struct timespec monotonic;
    localtime_r(&wall,&local);
    clock_gettime(CLOCK_MONOTONIC,&monotonic);
    return from_local_time(&local,monotonic.tv_sec);
}
static int glass_hit(const Timer *t,bool hover,double x,double y,double w,double h) {
    if(x<0||y<0||w<=0||h<=0||x>=w||y>=h)return A_NONE;
    int sx=(int)(x*CW/w),sy=CH-1-(int)(y*CH/h);
    return clicked(t,hover,sx,sy);
}
static int safe_number(long n,int a,int b,int fallback) {
    return n<a||n>b?fallback:(int)n;
}
static int display_width(int size) {
    return size==SIZE_SMALL?176:(size==SIZE_LARGE?310:240);
}
#endif
