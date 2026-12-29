#include <assert.h>
#include <stdio.h>
#include "../model.h"
static void move(Moment *m, int sec) {
    m->now += sec;
    m->time += sec;
    while (m->time >= 86400) { ++m->day; m->weekday=(m->weekday+1)%7; m->time-=86400; }
}
int main(void) {
    Timer t = {0};
    Options o = defaults();
    Moment m = { 400, 1, 6*3600, 0 };
    advance(&t,&o,m);
    assert(t.state == TIMING && remaining(&t,m)==1800);
    move(&m,1759);
    assert(!advance(&t,&o,m) && remaining(&t,m)==41);
    toggle_pause(&t,&o,m);
    move(&m,7201);
    assert(!advance(&t,&o,m) && remaining(&t,m)==41 && t.state==PAUSED);
    toggle_pause(&t,&o,m);
    move(&m,41);
    assert(advance(&t,&o,m) && t.state==DUE && !advance(&t,&o,m));
    snooze(&t,m);
    move(&m,299);
    assert(!advance(&t,&o,m) && remaining(&t,m)==1);
    move(&m,1);
    assert(advance(&t,&o,m));
    move(&m,3600);
    assert(advance(&t,&o,m) && !advance(&t,&o,m));
    drink(&t,&o,m);
    assert(t.drinks==1 && t.state==TIMING && remaining(&t,m)==1800);
    move(&m,86400); assert(advance(&t,&o,m) && t.drinks==0);
    o.workOnly=true;
    m = (Moment){ 405, 1, 7*3600-1, 3000000 };
    assert(!advance(&t,&o,m) && t.state==OFF);
    move(&m,1); assert(!advance(&t,&o,m) && t.state==TIMING && remaining(&t,m)==1800);
    move(&m,9*3600);
    assert(!advance(&t,&o,m) && t.state==OFF);
    move(&m,15*3600); advance(&t,&o,m); assert(t.state==TIMING);
    toggle_pause(&t,&o,m); move(&m,86400);
    assert(!advance(&t,&o,m) && t.state==TIMING && remaining(&t,m)==1800);
    move(&m,3*86400); assert(!advance(&t,&o,m) && t.state==OFF);
    drink(&t,&o,m); assert(t.drinks==0 && t.state==OFF);
    o.start = 22*60; o.end = 6*60;
    m = (Moment){ 340, 5, 22*3600, 5000000 };
    assert(!advance(&t,&o,m) && t.state==TIMING);
    move(&m,3*3600); assert(advance(&t,&o,m) && t.state==DUE);
    move(&m,5*3600); assert(!advance(&t,&o,m) && t.state==OFF);
    move(&m,2*86400-3600); assert(!advance(&t,&o,m) && t.state==OFF);
    assert(read_clock(L"7:05")==425 && read_clock(L"23:59")==1439);
    assert(read_clock(L"00:00")==0 && read_clock(L"24:01")==-1 && read_clock(L"09:60")==-1);
    assert(read_clock(L"10:1")==-1 && read_clock(L"19:19a")==-1 && read_clock(L"")==-1);
    assert(read_minutes(L"0")==-1 && read_minutes(L"120")==120 && read_minutes(L"121")==-1);
    assert(read_minutes(L"15")==15 && read_minutes(L"3x")==-1);
    puts("Passed: countdown, pause, alert, snooze, sleep, daily log, shift boundaries, weekdays, overnight shifts, time and interval input.");
}
