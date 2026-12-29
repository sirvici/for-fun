#include <assert.h>
#include <stdio.h>
#include "../desktop.h"

static int ordinal(int year,int dayOfYear) {
    struct tm t={.tm_year=year-1900,.tm_yday=dayOfYear};
    return from_local_time(&t,12).day;
}
int main(void) {
    assert(ordinal(2023,364)+1==ordinal(2024,0));
    assert(ordinal(2024,365)+1==ordinal(2025,0));
    assert(ordinal(2100,364)+1==ordinal(2101,0));
    Moment now=current_moment();
    assert(now.weekday>=0 && now.weekday<7 && now.time>=0 && now.time<86400);
    assert(now.day>0 && now.now>0);
    Timer t={0};
    Options o=defaults();advance(&t,&o,now);
    assert(remaining(&t,now)==1800);
    for(int size=0;size<3;size++){
        double w=display_width(size), h=(int)(w*CH/CW+.5);
        double controls=h*(1.-334./CH);
        t.state=TIMING;
        assert(glass_hit(&t,true,w*76./CW,controls,w,h)==A_DRINK);
        assert(glass_hit(&t,true,w*163./CW,controls,w,h)==A_PAUSE);
        assert(glass_hit(&t,true,w*204./CW,controls,w,h)==A_PREFS);
        assert(glass_hit(&t,false,w*212./CW,h*0.91,w,h)==A_MENU);
        assert(glass_hit(&t,true,-1,12,w,h)==A_NONE);
        t.state=OFF;
        assert(glass_hit(&t,true,w*76./CW,controls,w,h)==A_PREFS);
        t.state=DUE;
        assert(glass_hit(&t,false,w*.3,controls,w,h)==A_DRINK);
        assert(glass_hit(&t,false,w*.75,controls,w,h)==A_WAIT);
    }
    t.state=TIMING;
    t.due=now.now+10;
    now.now+=9; assert(!advance(&t,&o,now));
    now.now++; assert(advance(&t,&o,now));
    snooze(&t,now); now.now+=300;
    assert(advance(&t,&o,now));
    drink(&t,&o,now);
    assert(t.drinks==1&&t.span==1800);
    puts("Passed: localized dates, AppKit coordinate conversion, all three widget sizes, test alarm, snooze and log.");
}
