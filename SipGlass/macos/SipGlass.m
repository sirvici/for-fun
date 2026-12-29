#import <Cocoa/Cocoa.h>
#include <math.h>
#include <zlib.h>
#include "desktop.h"

@class SipController;
static SipController *controller;
static NSPanel *glass;
static Options opt;
static Timer timer;
static BOOL hover,dragging;
static int hot;
static int64_t lastTick=-1;
static Pixel backing[RW*RH];
#define defaultsDB [NSUserDefaults standardUserDefaults]

@interface SipController : NSObject <NSApplicationDelegate, NSMenuDelegate>
- (void)handle:(int)action;
- (void)openMenu;
- (void)tick:(NSTimer *)sender;
- (void)openPreferences;
@end

static BOOL loadAtlas(void) {
    NSString *path=[[NSBundle mainBundle] pathForResource:@"Glass" ofType:@"dat"];
    if(!path)return NO;
    NSData *image=[NSData dataWithContentsOfFile:path];
    if(!image || ![image length])return NO;
    uLongf size=(uLongf)AW*AH*sizeof(Pixel);
    atlas=malloc(size);
    if(!atlas)return NO;
    int result=uncompress((Bytef *)atlas,&size,[image bytes],[image length]);
    return result==Z_OK && size==(uLongf)AW*AH*sizeof(Pixel);
}
static void loadPreferences(void) {
    NSUserDefaults *d=defaultsDB;
    opt=defaults();
    if(![d boolForKey:@"HasSettings"])return;
    opt.interval=safe_number([d integerForKey:@"Minutes"],1,120,30);
    opt.workOnly=[d boolForKey:@"WorkHours"];
    opt.start=safe_number([d integerForKey:@"WorkStart"],0,1439,420);
    opt.end=safe_number([d integerForKey:@"WorkEnd"],0,1439,960);
    if(opt.start==opt.end){ opt.start=420;opt.end=960; }
    opt.days=safe_number([d integerForKey:@"Weekdays"],1,127,WEEKDAYS);
    opt.size=safe_number([d integerForKey:@"Size"],0,2,SIZE_MEDIUM);
    opt.sound=[d boolForKey:@"Sound"];
    timer.day=safe_number([d integerForKey:@"LocalDay"],0,4000000,0);
    timer.drinks=safe_number([d integerForKey:@"Drinks"],0,999,0);
}
static void savePreferences(void) {
    NSUserDefaults *d=defaultsDB;
    [d setInteger:opt.interval forKey:@"Minutes"];
    [d setBool:opt.workOnly forKey:@"WorkHours"];
    [d setInteger:opt.start forKey:@"WorkStart"];
    [d setInteger:opt.end forKey:@"WorkEnd"];
    [d setInteger:opt.days forKey:@"Weekdays"];
    [d setInteger:opt.size forKey:@"Size"];
    [d setBool:opt.sound forKey:@"Sound"];
    [d setInteger:timer.day forKey:@"LocalDay"];
    [d setInteger:timer.drinks forKey:@"Drinks"];
    [d setBool:YES forKey:@"HasSettings"];
}
static void rememberPosition(void) {
    NSRect r=[glass frame];
    [defaultsDB setDouble:r.origin.x forKey:@"Left"];
    [defaultsDB setDouble:r.origin.y forKey:@"Bottom"];
    [defaultsDB setBool:YES forKey:@"Moved"];
}
static NSRect onScreen(NSRect r) {
    NSRect nearest=[[NSScreen mainScreen] visibleFrame];
    double maxArea=0;
    for(NSScreen *s in [NSScreen screens]) {
        NSRect a=[s visibleFrame];
        double w=fmin(NSMaxX(a),NSMaxX(r))-fmax(NSMinX(a),NSMinX(r));
        double h=fmin(NSMaxY(a),NSMaxY(r))-fmax(NSMinY(a),NSMinY(r));
        if(w>0&&h>0&&w*h>maxArea){maxArea=w*h;nearest=a;}
    }
    r.origin.x=round(fmax(NSMinX(nearest),fmin(r.origin.x,NSMaxX(nearest)-r.size.width)));
    r.origin.y=round(fmax(NSMinY(nearest),fmin(r.origin.y,NSMaxY(nearest)-r.size.height)));
    return r;
}
static NSRect windowFrame(BOOL startup) {
    NSRect s=[[NSScreen mainScreen] visibleFrame];
    double w=display_width(opt.size),h=round(w*CH/CW);
    NSRect r=NSMakeRect(NSMaxX(s)-w-16,NSMaxY(s)-h-44,w,h);
    if(startup && [defaultsDB boolForKey:@"Moved"]) {
        r.origin=NSMakePoint([defaultsDB doubleForKey:@"Left"],[defaultsDB doubleForKey:@"Bottom"]);
    } else if(!startup) {
        NSRect old=[glass frame];
        r.origin.x=old.origin.x+(old.size.width-w)/2;
        r.origin.y=NSMaxY(old)-h;
    }
    return onScreen(r);
}
static void redraw(void) {
    if([glass isVisible])[[glass contentView] setNeedsDisplay:YES];
}
static void reveal(void) {
    if(![glass isVisible]){
        [glass setFrame:onScreen([glass frame]) display:NO];
        hover=NO;hot=A_NONE;
    }
    [glass orderFrontRegardless];
    redraw();
}
static void alertSound(void) {
    if(!opt.sound)return;
    NSSound *sound=[NSSound soundNamed:@"Glass"];
    if(![sound play])NSBeep();
}

@interface GlassView : NSView
@end
static NSPoint downAt,origin;
static int pressed;
@implementation GlassView
- (instancetype)initWithFrame:(NSRect)r {
    self=[super initWithFrame:r];
    if(self){
        NSUInteger flags=NSTrackingMouseEnteredAndExited|NSTrackingMouseMoved|
            NSTrackingActiveAlways|NSTrackingInVisibleRect;
        NSTrackingArea *area=[[NSTrackingArea alloc] initWithRect:[self bounds] options:flags owner:self userInfo:nil];
        [self addTrackingArea:area];
    }
    return self;
}
- (BOOL)isOpaque{return NO;}
- (BOOL)acceptsFirstMouse:(NSEvent *)e{(void)e;return YES;}
- (void)drawRect:(NSRect)dirty {
    (void)dirty;
    NSRect bounds=[self bounds];
    double scale=[[self window] backingScaleFactor];
    int w=clamp_int((int)round(bounds.size.width*scale),1,RW);
    int h=clamp_int((int)round(bounds.size.height*scale),1,RH);
    compose(&opt,&timer,current_moment(),hover,hot);
    output_pixels(backing,w,h);
    CGColorSpaceRef colors=CGColorSpaceCreateDeviceRGB();
    CGContextRef memory=CGBitmapContextCreate(backing,w,h,8,(size_t)w*4,colors,
        kCGImageAlphaPremultipliedFirst|kCGBitmapByteOrder32Little);
    CGColorSpaceRelease(colors);
    if(!memory)return;
    CGImageRef image=CGBitmapContextCreateImage(memory);
    CGContextRelease(memory);
    if(!image)return;
    CGContextRef output=[[NSGraphicsContext currentContext] CGContext];
    CGContextSaveGState(output);
    CGContextSetBlendMode(output,kCGBlendModeCopy);
    CGContextSetInterpolationQuality(output,kCGInterpolationHigh);
    CGContextDrawImage(output,bounds,image);
    CGContextRestoreGState(output);
    CGImageRelease(image);
}
- (int)controlAt:(NSEvent *)event hovered:(BOOL)over {
    NSPoint p=[self convertPoint:[event locationInWindow] fromView:nil];
    NSSize size=[self bounds].size;
    return glass_hit(&timer,over,p.x,p.y,size.width,size.height);
}
- (void)mouseMoved:(NSEvent*)event {
    if(dragging)return;
    int next=[self controlAt:event hovered:YES];
    if(!hover||hot!=next){hover=YES;hot=next;redraw();}
}
- (void)mouseEntered:(NSEvent*)event {[self mouseMoved:event];}
- (void)mouseExited:(NSEvent*)event {
    (void)event;
    hover=NO;hot=A_NONE;redraw();
}
- (void)rightMouseDown:(NSEvent*)event {
    (void)event;pressed=A_NONE;dragging=NO;
    [controller openMenu];
}
- (void)mouseDown:(NSEvent*)event {
    if([event modifierFlags]&NSEventModifierFlagControl){[self rightMouseDown:event];return;}
    downAt=[NSEvent mouseLocation]; origin=[glass frame].origin;
    dragging=NO;
    pressed=[self controlAt:event hovered:hover];
}
- (void)mouseDragged:(NSEvent*)event {
    (void)event;
    if(pressed==A_NONE)return;
    NSPoint point=[NSEvent mouseLocation];
    double dx=point.x-downAt.x,dy=point.y-downAt.y;
    if(!dragging&&(fabs(dx)>3||fabs(dy)>3)){
        dragging=YES;hover=NO;hot=A_NONE;redraw();
    }
    if(dragging)[glass setFrameOrigin:NSMakePoint(round(origin.x+dx),round(origin.y+dy))];
}
- (void)mouseUp:(NSEvent*)event {
    int a=pressed;pressed=A_NONE;
    if(dragging){
        dragging=NO;
        [glass setFrame:onScreen([glass frame]) display:YES];
        rememberPosition();
    } else if(a==A_MENU)[controller openMenu];
    else if(a!=A_NONE&&a==[self controlAt:event hovered:hover])[controller handle:a];
}
@end

static NSStatusItem *statusItem;
static NSTimer *pulse;
static NSWindow *preferences;
static NSTextField *intervalField,*startField,*endField,*warning;
static NSButton *hoursToggle,*soundToggle,*days[7];
static id timerActivity;

static void scheduleActivity(void) {
    BOOL counting=timer.state==TIMING || timer.state==DUE;
    if(counting && !timerActivity) {
        timerActivity=[[NSProcessInfo processInfo] beginActivityWithOptions:NSActivityUserInitiatedAllowingIdleSystemSleep
                 reason:@"Keep the current drink reminder on time"];
    } else if(!counting && timerActivity){
        [[NSProcessInfo processInfo] endActivity:timerActivity];timerActivity=nil;
    }
}
static NSMenuItem *addItem(NSMenu *menu,NSString *name,int tag) {
    NSMenuItem *item=[[NSMenuItem alloc] initWithTitle:name action:tag?@selector(menuAction:):NULL keyEquivalent:@""];
    [item setEnabled:tag!=0];
    if(tag){[item setTarget:controller];[item setTag:tag];}
    [menu addItem:item];
    return item;
}
static void divider(NSMenu *m){[m addItem:[NSMenuItem separatorItem]];}
static void fillMenu(NSMenu *m) {
    [m removeAllItems];[m setAutoenablesItems:NO];
    addItem(m,[NSString stringWithFormat:@"Drinks logged today: %d",timer.drinks],0);
    if(![glass isVisible]) addItem(m,@"Show glass",A_SHOW);
    if(timer.state!=OFF) {
        addItem(m,@"Log water",A_DRINK);
        if(timer.state==DUE)addItem(m,@"Remind me in 5 minutes",A_WAIT);
        addItem(m,timer.state==PAUSED?@"Resume":@"Pause",A_PAUSE);
    }
    divider(m);
    addItem(m,[NSString stringWithFormat:@"Settings…   ·   %d min",opt.interval],A_PREFS);
    if(timer.state!=OFF)addItem(m,@"Test reminder in 10 seconds",A_TEST);
    NSMenu *sizes=[[NSMenu alloc] initWithTitle:@"Glass size"];
    [sizes setAutoenablesItems:NO];
    for(int i=0;i<3;i++){
        NSString *s=i==0?@"Small":i==1?@"Medium":@"Large";
        [addItem(sizes,s,A_SMALL+i) setState:opt.size==i?NSControlStateValueOn:NSControlStateValueOff];
    }
    NSMenuItem *sizeItem=addItem(m,@"Glass size",0);
    [sizeItem setSubmenu:sizes];[sizeItem setEnabled:YES];
    divider(m);
    if([glass isVisible])addItem(m,timer.state==PAUSED?@"Hide glass":
        @"Hide until next reminder",A_HIDE);
    [addItem(m,@"Quit SipGlass",A_QUIT) setKeyEquivalent:@"q"];
}

static NSTextField *caption(NSView *host,NSString *s,NSRect frame,BOOL strong,BOOL subtle) {
    NSTextField *f=[NSTextField labelWithString:s];
    [f setFrame:frame];[f setAlignment:NSTextAlignmentLeft];
    [f setFont:strong?[NSFont boldSystemFontOfSize:15]:[NSFont systemFontOfSize:subtle?12:13]];
    if(subtle)[f setTextColor:[NSColor secondaryLabelColor]];
    [host addSubview:f];return f;
}
static NSTextField *edit(NSView *host,NSString *value,NSString *name,NSRect frame) {
    NSTextField *f=[NSTextField textFieldWithString:value];
    [f setFrame:frame];[f setAlignment:NSTextAlignmentCenter];
    [f setFont:[NSFont systemFontOfSize:14]];
    [f setAccessibilityLabel:name];
    [host addSubview:f];return f;
}
static NSButton *check(NSView *host,NSString *text,BOOL checked,NSRect frame,SEL action) {
    NSButton *b=[NSButton checkboxWithTitle:text target:controller action:action];
    [b setFrame:frame];
    [b setState:checked?NSControlStateValueOn:NSControlStateValueOff];
    [host addSubview:b];return b;
}
static void toggleScheduleFields(void) {
    BOOL enabled=[hoursToggle state]==NSControlStateValueOn;
    [startField setEnabled:enabled];[endField setEnabled:enabled];
    for(int i=0;i<7;i++)[days[i] setEnabled:enabled];
}
static NSString *clockText(int minutes){
    return [NSString stringWithFormat:@"%02d:%02d",minutes/60,minutes%60];
}
static int minutesIn(NSTextField *field,BOOL clock) {
    NSString *value=[field stringValue];
    NSUInteger len=[value length];
    if(len>5)return -1;
    wchar_t text[6]={0};
    for(NSUInteger i=0;i<len;i++){
        text[i]=[value characterAtIndex:i];if(!text[i])return -1;
    }
    return clock?read_clock(text):read_minutes(text);
}
static void warnAt(NSTextField *field,NSString *msg) {
    [warning setStringValue:msg];
    if(field)[field selectText:nil];
    NSBeep();
}

@implementation SipController
- (void)applicationDidFinishLaunching:(NSNotification *)note {
    (void)note;
    loadPreferences();
    if(!loadAtlas()){
        NSAlert *alert=[[NSAlert alloc] init];
        [alert setMessageText:@"SipGlass could not load its artwork."];
        [alert setInformativeText:@"Extract the entire SipGlass app from the original archive."];
        [alert runModal];[[NSApplication sharedApplication] terminate:nil];return;
    }
    Moment m=current_moment();advance(&timer,&opt,m);
    NSRect frame=windowFrame(YES);
    glass=[[NSPanel alloc] initWithContentRect:frame styleMask:NSWindowStyleMaskBorderless|NSWindowStyleMaskNonactivatingPanel
                                 backing:NSBackingStoreBuffered defer:NO];
    [glass setTitle:@"SipGlass"];[glass setReleasedWhenClosed:NO];
    [glass setOpaque:NO];[glass setBackgroundColor:[NSColor clearColor]];
    [glass setHasShadow:NO];[glass setHidesOnDeactivate:NO];
    [glass setFloatingPanel:YES];[glass setBecomesKeyOnlyIfNeeded:YES];
    [glass setLevel:NSFloatingWindowLevel];
    [glass setAcceptsMouseMovedEvents:YES];
    [glass setCollectionBehavior:NSWindowCollectionBehaviorCanJoinAllSpaces|
        NSWindowCollectionBehaviorFullScreenAuxiliary|NSWindowCollectionBehaviorIgnoresCycle|
        NSWindowCollectionBehaviorStationary];
    GlassView *art=[[GlassView alloc] initWithFrame:NSMakeRect(0,0,frame.size.width,frame.size.height)];
    [glass setContentView:art];
    statusItem=[[NSStatusBar systemStatusBar] statusItemWithLength:NSVariableStatusItemLength];
    NSImage *symbol=[NSImage imageWithSystemSymbolName:@"drop.fill" accessibilityDescription:@"SipGlass"];
    if(symbol){[symbol setTemplate:YES];[[statusItem button] setImage:symbol];}
    else [[statusItem button] setTitle:@"Sip"];
    [[statusItem button] setToolTip:@"SipGlass"];
    NSMenu *menu=[[NSMenu alloc] initWithTitle:@"SipGlass"];
    fillMenu(menu);[menu setDelegate:self];[statusItem setMenu:menu];
    pulse=[NSTimer timerWithTimeInterval:0.4 target:self selector:@selector(tick:) userInfo:nil repeats:YES];
    [pulse setTolerance:0.08];
    [[NSRunLoop mainRunLoop] addTimer:pulse forMode:NSRunLoopCommonModes];
    scheduleActivity();reveal();
}
- (void)applicationDidChangeScreenParameters:(NSNotification*)note {
    (void)note;
    if(glass)[glass setFrame:onScreen([glass frame]) display:YES];
}
- (BOOL)applicationShouldHandleReopen:(NSApplication *)sender hasVisibleWindows:(BOOL)any {
    (void)sender;(void)any;
    if(glass)reveal();
    return YES;
}
- (void)applicationWillTerminate:(NSNotification *)note {
    (void)note;
    [pulse invalidate];
    if(timerActivity)[[NSProcessInfo processInfo] endActivity:timerActivity];
    if(statusItem)[[NSStatusBar systemStatusBar] removeStatusItem:statusItem];
    if(glass){rememberPosition();savePreferences();}
}
- (void)tick:(NSTimer *)sender {
    (void)sender;
    Moment now=current_moment();
    if(now.now==lastTick)return;
    lastTick=now.now;
    State old=timer.state;
    BOOL due=advance(&timer,&opt,now);
    if(timer.state!=old)scheduleActivity();
    if(due){alertSound();reveal();}
    else if(timer.state==TIMING||old!=timer.state)redraw();
}
- (void)menuNeedsUpdate:(NSMenu *)menu {
    [self tick:nil];fillMenu(menu);
}
- (void)openMenu {
    [self tick:nil];hover=NO;hot=A_NONE;redraw();
    NSMenu *menu=[[NSMenu alloc] initWithTitle:@"SipGlass"];
    fillMenu(menu);[menu popUpMenuPositioningItem:nil atLocation:[NSEvent mouseLocation] inView:nil];
}
- (void)menuAction:(NSMenuItem *)item {[self handle:(int)[item tag]];}
- (void)handle:(int)action {
    [self tick:nil];
    Moment m=current_moment();
    switch(action){
        case A_DRINK:drink(&timer,&opt,m);savePreferences();break;
        case A_WAIT:snooze(&timer,m);break;
        case A_PAUSE:toggle_pause(&timer,&opt,m);break;
        case A_SMALL:case A_MEDIUM:case A_LARGE:
            opt.size=action-A_SMALL;
            [glass setFrame:windowFrame(NO) display:YES];
            rememberPosition();savePreferences();break;
        case A_TEST:
            if(timer.state!=OFF)begin_interval(&timer,m,10,false);
            break;
        case A_PREFS:[self openPreferences];return;
        case A_HIDE:
            hover=NO;hot=A_NONE;[glass orderOut:nil];return;
        case A_SHOW:break;
        case A_QUIT:[[NSApplication sharedApplication] terminate:nil];return;
        default:return;
    }
    scheduleActivity();reveal();
}
- (void)changeSchedule:(id)sender {
    (void)sender;[warning setStringValue:@""];toggleScheduleFields();
}
- (void)cancelPreferences:(id)sender {
    (void)sender;[preferences close];
}
- (void)saveChanges:(id)sender {
    (void)sender;
    Options next=opt;
    next.interval=minutesIn(intervalField,NO);
    if(next.interval<0){
        warnAt(intervalField,@"Enter an interval from 1 to 120 minutes.");return;
    }
    next.sound=[soundToggle state]==NSControlStateValueOn;
    next.workOnly=[hoursToggle state]==NSControlStateValueOn;
    if(next.workOnly) {
        next.start=minutesIn(startField,YES);next.end=minutesIn(endField,YES);
        if(next.start<0||next.end<0){
            warnAt(next.start<0?startField:endField,@"Use 24-hour times, such as 07:00 or 16:30.");return;
        }
        if(next.start==next.end){
            warnAt(endField,@"Start and end times must be different.");return;
        }
        next.days=0;
        for(int i=0;i<7;i++)if([days[i] state]==NSControlStateValueOn)next.days|=1<<i;
        if(!next.days){warnAt(nil,@"Select at least one workday.");return;}
    }
    BOOL restart=next.interval!=opt.interval || next.start!=opt.start || next.end!=opt.end ||
        next.days!=opt.days || next.workOnly!=opt.workOnly;
    opt=next;
    Moment now=current_moment();
    if(restart)start_timer(&timer,&opt,now);
    [self tick:nil];scheduleActivity();savePreferences();
    [preferences close];redraw();
}
- (void)openPreferences {
    NSApplication *application=[NSApplication sharedApplication];
    [application activateIgnoringOtherApps:YES];
    if([preferences isVisible]){[preferences makeKeyAndOrderFront:nil];return;}
    preferences=[[NSWindow alloc] initWithContentRect:NSMakeRect(0,0,452,400)
        styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskClosable backing:NSBackingStoreBuffered defer:NO];
    [preferences setTitle:@"SipGlass Settings"];
    [preferences setReleasedWhenClosed:NO];
    [preferences setLevel:NSFloatingWindowLevel];
    NSView *v=[preferences contentView];
    caption(v,@"Reminders",NSMakeRect(24,356,404,23),YES,NO);
    caption(v,@"Remind me every",NSMakeRect(24,318,130,24),NO,NO);
    intervalField=edit(v,[NSString stringWithFormat:@"%d",opt.interval],
        @"Minutes between reminders",NSMakeRect(162,319,68,25));
    caption(v,@"minutes  (1–120)",NSMakeRect(243,318,185,24),NO,NO);
    soundToggle=check(v,@"Play a sound with reminders",
        opt.sound,NSMakeRect(23,280,406,25),NULL);
    NSBox *line=[[NSBox alloc] initWithFrame:NSMakeRect(24,261,404,2)];
    [line setBoxType:NSBoxSeparator];[v addSubview:line];
    caption(v,@"Work hours",NSMakeRect(24,223,404,24),YES,NO);
    hoursToggle=check(v,@"Only remind me during work hours",
        opt.workOnly,NSMakeRect(23,192,406,25),@selector(changeSchedule:));
    caption(v,@"From",NSMakeRect(24,150,76,25),NO,NO);
    startField=edit(v,clockText(opt.start),@"Shift starts",NSMakeRect(104,153,96,25));
    caption(v,@"Until",NSMakeRect(249,150,76,25),NO,NO);
    endField=edit(v,clockText(opt.end),@"Shift ends",NSMakeRect(332,153,96,25));
    NSString *weekday[7]={@"Sun",@"Mon",@"Tue",@"Wed",
                          @"Thu",@"Fri",@"Sat"};
    for(int i=0;i<7;i++) {
        int day=(i+1)%7;
        int col=i%4;
        days[day]=check(v,weekday[day],(opt.days&(1<<day))!=0,NSMakeRect(23+col*104,116-(i/4)*28,94,22),NULL);
    }
    caption(v,@"Use 24-hour times and select the days your shift starts.",
        NSMakeRect(24,62,404,21),NO,YES);
    warning=caption(v,@"",NSMakeRect(24,40,404,21),NO,YES);
    [warning setTextColor:[NSColor systemRedColor]];
    NSButton *cancel=[NSButton buttonWithTitle:@"Cancel" target:self action:@selector(cancelPreferences:)];
    [cancel setFrame:NSMakeRect(235,10,96,32)];[cancel setKeyEquivalent:@"\033"];[v addSubview:cancel];
    NSButton *save=[NSButton buttonWithTitle:@"Save" target:self action:@selector(saveChanges:)];
    [save setFrame:NSMakeRect(335,10,96,32)];[save setKeyEquivalent:@"\r"];[v addSubview:save];
    toggleScheduleFields();
    [preferences center];[preferences makeKeyAndOrderFront:nil];
    [preferences makeFirstResponder:intervalField];[intervalField selectText:nil];
}
@end

int main(void) {
    @autoreleasepool {
        NSApplication *application=[NSApplication sharedApplication];
        [application setActivationPolicy:NSApplicationActivationPolicyAccessory];
        controller=[SipController new];
        [application setDelegate:controller];
        [application run];
        free(atlas);
    }
    return 0;
}
