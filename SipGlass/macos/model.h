#ifndef SIP_MODEL_H
#define SIP_MODEL_H
#include <stdint.h>
#include <stdbool.h>
#include <wchar.h>

/* Times are in minutes after local midnight. Bit zero is Sunday. */
enum { ALL_DAYS = 127, WEEKDAYS = 62, INACTIVE = -2, NO_SHIFT_LIMIT = -1 };
enum { SIZE_SMALL, SIZE_MEDIUM, SIZE_LARGE };
typedef struct {
    int interval, start, end, days, size;
    bool workOnly, sound, english;
} Options;
typedef struct {
    int day, weekday, time; /* local calendar day ordinal, Sunday=0, second of day */
    int64_t now;           /* elapsed seconds, including sleep */
} Moment;
typedef enum { OFF, TIMING, PAUSED, DUE } State;
typedef struct {
    State state;
    int shift, span, held, day, drinks;
    int64_t due, ring, thanks;
    bool snoozed;
} Timer;

static inline Options defaults(void) {
    return (Options){30, 7*60, 16*60, WEEKDAYS, SIZE_MEDIUM, false, true, false};
}
static inline int shift_id(const Options *o, Moment m) {
    if (!o->workOnly) return NO_SHIFT_LIMIT;
    int min = m.time / 60, weekday = m.weekday, day = m.day;
    if (o->start < o->end) {
        if (min < o->start || min >= o->end) return INACTIVE;
    } else {
        if (min >= o->end && min < o->start) return INACTIVE;
        if (min < o->end) { weekday = (weekday+6)%7; --day; }
    }
    return (o->days & (1 << weekday)) ? day : INACTIVE;
}
static inline void begin_interval(Timer *t, Moment m, int seconds, bool snoozed) {
    t->state = TIMING; t->span = seconds; t->due = m.now + seconds;
    t->snoozed = snoozed; t->held = 0; t->thanks = 0;
}
static inline void start_timer(Timer *t, const Options *o, Moment m) {
    t->shift = shift_id(o,m);
    begin_interval(t, m, o->interval*60, false);
    if (t->shift == INACTIVE) t->state = OFF;
}
static inline int remaining(const Timer *t, Moment m) {
    if (t->state == PAUSED) return t->held;
    if (t->state != TIMING || t->due <= m.now) return 0;
    return (int)(t->due - m.now);
}
/* Returns true once per alert, even if the computer slept through several. */
static inline bool advance(Timer *t, const Options *o, Moment m) {
    if (m.day != t->day) { t->day = m.day; t->drinks = 0; }
    if (shift_id(o, m) != t->shift) start_timer(t,o,m);
    if (t->state == TIMING && m.now >= t->due) {
        t->state = DUE; t->thanks = 0; t->ring = m.now;
    }
    if (t->state == DUE && m.now >= t->ring) {
        t->ring = m.now + o->interval*60;
        return true;
    }
    return false;
}
static inline void drink(Timer *t, const Options *o, Moment m) {
    if (t->state == OFF) return;
    if (t->drinks < 999) ++t->drinks;
    begin_interval(t,m,o->interval*60,false);
    t->thanks = m.now+3;
}
static inline void snooze(Timer *t, Moment m) {
    if (t->state == DUE) begin_interval(t,m,300,true);
}
static inline void toggle_pause(Timer *t, const Options *o, Moment m) {
    t->thanks = 0;
    if (t->state == OFF) return;
    if (t->state == PAUSED) { t->state = TIMING; t->due = m.now+t->held; }
    else {
        if (t->state == DUE) begin_interval(t,m,o->interval*60,false);
        t->held = remaining(t,m); t->state = PAUSED;
    }
}
static inline int numeral(wchar_t c) {
    if (c >= L'0' && c <= L'9') return c-L'0';
    if (c >= 0x6F0 && c <= 0x6F9) return c-0x6F0;
    if (c >= 0x660 && c <= 0x669) return c-0x660;
    return -1;
}
static inline int parse_number(const wchar_t **p) {
    int n = 0, d, count = 0;
    while ((d=numeral(**p)) >= 0) {
        if (++count > 3) return -1;
        n = n*10+d; ++*p;
    }
    return count ? n : -1;
}
static inline int read_minutes(const wchar_t *p) {
    int n = parse_number(&p);
    return *p || n < 1 || n > 120 ? -1 : n;
}
static inline int read_clock(const wchar_t *p) {
    const wchar_t *start = p;
    int h = parse_number(&p);
    if (p-start>2 || h<0 || h>23 || *p!=L':') return -1;
    start = ++p;
    int m = parse_number(&p);
    if (*p || p-start!=2 || m<0 || m>59) return -1;
    return 60*h+m;
}
#endif
