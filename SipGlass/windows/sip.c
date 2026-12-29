#define _WIN32_WINNT 0x0a00
#define WINVER 0x0A00
#define _WIN32_IE 0x0A00
#ifndef UNICODE
#define UNICODE
#endif
#define _UNICODE
#define COBJMACROS
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <windowsx.h>
#include <commctrl.h>
#include <shellapi.h>
#include <shlobj.h>
#include <initguid.h>
#include <wincodec.h>
#include <strsafe.h>
#include "ids.h"
#include "draw.h"

static const wchar_t appName[]=L"SipGlass", winClass[]=L"SipGlass.Widget.1";
static HINSTANCE module;
static HWND widget,settings;
static UINT restoreTray;
static bool trayAdded,hidden,busy,shuttingDown;
static NOTIFYICONDATAW tray;
static HICON icon;
static Options opt;
static Timer timer;
static wchar_t ini[MAX_PATH];
static POINT pos,press,origin;
static SIZE dims;
static bool hover,dragging,changing;
static int hot,pressed;
static HDC canvas;
static HBITMAP bitmap;
static HGDIOBJ previous;
static Pixel *bits;
static int64_t lastSecond=-1;
enum { TRAY_MSG=WM_APP+91, REVEAL=WM_APP+92, PULSE=1 };
#define L10N(en,fa) (opt.english?L##en:L##fa)
#define LEN(arr) (sizeof(arr)/sizeof((arr)[0]))
#define TRYHR(expr) do { if (FAILED(expr)) goto cleanup; } while(0)

static void errorBox(HWND h,const wchar_t *msg){
    MessageBoxW(h,msg,appName,MB_OK|MB_ICONWARNING|MB_TOPMOST|(opt.english?0:MB_RTLREADING|MB_RIGHT));
}

static Moment clockNow(void){
    SYSTEMTIME ct;
    FILETIME ft;
    GetLocalTime(&ct);
    SystemTimeToFileTime(&ct,&ft);
    ULARGE_INTEGER value;
    value.LowPart=ft.dwLowDateTime;
    value.HighPart=ft.dwHighDateTime;
    return (Moment){ (int)(value.QuadPart/864000000000ULL),ct.wDayOfWeek,
        ct.wHour*3600+ct.wMinute*60+ct.wSecond,(int64_t)(GetTickCount64()/1000ULL) };
}

/* Decode the single embedded PNG with Windows Imaging Component. */
static bool readAtlas(void) {
    IWICImagingFactory *factory=NULL;
    IWICStream *stream=NULL;
    IWICBitmapDecoder *decoder=NULL;
    IWICBitmapFrameDecode *frame=NULL;
    IWICFormatConverter *conv=NULL;
    bool success=false;
    UINT w=0,h=0;
    HRSRC info=FindResourceW(module,MAKEINTRESOURCEW(ID_SPRITES),RT_RCDATA);
    if(!info)return false;
    HGLOBAL data=LoadResource(module,info);
    BYTE *png=data?(BYTE*)LockResource(data):NULL;
    DWORD count=SizeofResource(module,info);
    if(!png||!count)return false;
    TRYHR(CoCreateInstance(&CLSID_WICImagingFactory,NULL,CLSCTX_INPROC_SERVER,
                           &IID_IWICImagingFactory,(void**)&factory));
    TRYHR(IWICImagingFactory_CreateStream(factory,&stream));
    TRYHR(IWICStream_InitializeFromMemory(stream,png,count));
    TRYHR(IWICImagingFactory_CreateDecoderFromStream(factory,(IStream*)stream,NULL,
                                        WICDecodeMetadataCacheOnLoad,&decoder));
    TRYHR(IWICBitmapDecoder_GetFrame(decoder,0,&frame));
    TRYHR(IWICBitmapFrameDecode_GetSize(frame,&w,&h));
    if(w!=AW||h!=AH)goto cleanup;
    TRYHR(IWICImagingFactory_CreateFormatConverter(factory,&conv));
    TRYHR(IWICFormatConverter_Initialize(conv,(IWICBitmapSource*)frame,
                &GUID_WICPixelFormat32bppPBGRA,WICBitmapDitherTypeNone,NULL,0.0,WICBitmapPaletteTypeCustom));
    atlas=malloc((size_t)AW*AH*sizeof(Pixel));
    if(!atlas)goto cleanup;
    TRYHR(IWICFormatConverter_CopyPixels(conv,NULL,AW*4,AW*AH*4,(BYTE*)atlas));
    success=true;
cleanup:
    if(conv)IWICFormatConverter_Release(conv);
    if(frame)IWICBitmapFrameDecode_Release(frame);
    if(decoder)IWICBitmapDecoder_Release(decoder);
    if(stream)IWICStream_Release(stream);
    if(factory)IWICImagingFactory_Release(factory);
    return success;
}
static int getOption(const wchar_t *key,int fallback,int minimum,int maximum){
    if(!*ini)return fallback;
    int v=(int)GetPrivateProfileIntW(appName,key,fallback,ini);
    return v<minimum||v>maximum ? fallback:v;
}
static void loadOptions(void){
    opt=defaults();
    wchar_t prefix[MAX_PATH];
    if(SUCCEEDED(SHGetFolderPathW(NULL,CSIDL_LOCAL_APPDATA|CSIDL_FLAG_CREATE,NULL,SHGFP_TYPE_CURRENT,prefix))
        && SUCCEEDED(StringCchCatW(prefix,LEN(prefix),L"\\SipGlass"))
        && (CreateDirectoryW(prefix,NULL)||GetLastError()==ERROR_ALREADY_EXISTS)
        && SUCCEEDED(StringCchPrintfW(ini,LEN(ini),L"%ls\\preferences.ini",prefix))){
        opt.interval=getOption(L"Minutes",opt.interval,1,120);
        opt.workOnly=getOption(L"WorkOnly",0,0,1);
        opt.start=getOption(L"Start",opt.start,0,1439);
        opt.end=getOption(L"End",opt.end,0,1439);
        if(opt.start==opt.end){ opt.start=420;opt.end=960; }
        opt.days=getOption(L"Days",opt.days,1,127);
        opt.size=getOption(L"Size",opt.size,0,2);
        opt.sound=getOption(L"Sound",1,0,1);
        opt.english=getOption(L"English",0,0,1);
        timer.day=getOption(L"Day",0,0,500000);
        timer.drinks=getOption(L"Count",0,0,999);
    }else ini[0]=0;
    RECT r;
    SystemParametersInfoW(SPI_GETWORKAREA,0,&r,0);
    int dpi=GetDpiForSystem();
    int x=r.right-MulDiv(CW+20,dpi,96);
    int y=r.top+MulDiv(52,dpi,96);
    pos.x=getOption(L"X",x,-200000,200000);
    pos.y=getOption(L"Y",y,-200000,200000);
}
static void saveOptions(void) {
    if(!*ini) return;
    wchar_t section[640],*p=section;
    const struct Entry {const wchar_t *key;int value;} entries[]={
        {L"Minutes",opt.interval},{L"WorkOnly",opt.workOnly},
        {L"Start",opt.start},{L"End",opt.end},{L"Days",opt.days},
        {L"Size",opt.size},{L"Sound",opt.sound},{L"English",opt.english},
        {L"X",pos.x},{L"Y",pos.y},{L"Day",timer.day},{L"Count",timer.drinks}
    };
    for(size_t i=0;i<LEN(entries);i++) {
        if(FAILED(StringCchPrintfW(p,LEN(section)-(p-section)-1,L"%ls=%d",entries[i].key,entries[i].value)))return;
        p+=wcslen(p)+1;
    }
    *p=0; WritePrivateProfileSectionW(appName,section,ini);
}
static void freeSurface(void){
    if(canvas&&previous) SelectObject(canvas,previous);
    if(bitmap) DeleteObject(bitmap);
    if(canvas) DeleteDC(canvas);
    canvas=NULL; bitmap=NULL; previous=NULL; bits=NULL;
}
static bool surface(int dpi) {
    int factor=opt.size==SIZE_SMALL?73:opt.size==SIZE_LARGE?129:100;
    int width=clamp_int(MulDiv(CW,dpi*factor,9600),120,RW);
    int height=MulDiv(CH,width,CW);
    if(canvas && dims.cx==width && dims.cy==height)return true;
    HDC dc=CreateCompatibleDC(NULL);
    if(!dc)return false;
    BITMAPINFO info={0};
    info.bmiHeader.biSize=sizeof(BITMAPINFOHEADER);
    info.bmiHeader.biWidth=width;
    info.bmiHeader.biHeight=-height;
    info.bmiHeader.biPlanes=1;
    info.bmiHeader.biBitCount=32;
    info.bmiHeader.biCompression=BI_RGB;
    void *data=NULL;
    HBITMAP replacement=CreateDIBSection(dc,&info,DIB_RGB_COLORS,&data,NULL,0);
    if(!replacement){DeleteDC(dc);return false;}
    HGDIOBJ before=SelectObject(dc,replacement);
    if(!before){DeleteObject(replacement);DeleteDC(dc);return false;}
    freeSurface();
    canvas=dc; bitmap=replacement; bits=data; previous=before;
    dims.cx=width; dims.cy=height;return true;
}
static void keepOnMonitor(void) {
    RECT bounds={pos.x,pos.y,pos.x+dims.cx,pos.y+dims.cy};
    HMONITOR monitor=MonitorFromRect(&bounds,MONITOR_DEFAULTTONEAREST);
    MONITORINFO info={.cbSize=sizeof(info)};
    if(!GetMonitorInfoW(monitor,&info))return;
    RECT r=info.rcWork;
    pos.x=clamp_int(pos.x,r.left,max(r.left,r.right-dims.cx));
    pos.y=clamp_int(pos.y,r.top,max(r.top,r.bottom-dims.cy));
}
static bool refresh(Moment now){
    if(!widget||hidden||!canvas||changing)return true;
    changing=true;
    compose(&opt,&timer,now,hover,hot);
    output_pixels(bits,dims.cx,dims.cy);
    POINT zero={0,0};
    BLENDFUNCTION blend={AC_SRC_OVER,0,255,AC_SRC_ALPHA};
    BOOL ok=UpdateLayeredWindow(widget,NULL,&pos,&dims,canvas,&zero,0,&blend,ULW_ALPHA);
    changing=false;
    return ok!=FALSE;
}
static void clearHover(void) {
    hover=false;hot=A_NONE;pressed=A_NONE;dragging=false;
}
static void showWidget(Moment now){
    hidden=false; keepOnMonitor();refresh(now);
    SetWindowPos(widget,HWND_TOPMOST,pos.x,pos.y,dims.cx,dims.cy,SWP_SHOWWINDOW|SWP_NOACTIVATE);
}
static void keepTray(void) {
    ZeroMemory(&tray,sizeof tray);
    tray.cbSize=sizeof(tray); tray.hWnd=widget;
    tray.uID=1; tray.uFlags=NIF_ICON|NIF_MESSAGE|NIF_TIP;
    tray.uCallbackMessage=TRAY_MSG; tray.hIcon=icon;
    StringCchCopyW(tray.szTip,LEN(tray.szTip),L10N("SipGlass  ·  Water reminder","SipGlass  ·  یادآور آب"));
    if(!Shell_NotifyIconW(trayAdded?NIM_MODIFY:NIM_ADD,&tray)){
        trayAdded=false;
        if(hidden)showWidget(clockNow());
    }else trayAdded=true;
}
static void tick(Moment m,bool force) {
    if(!force&&lastSecond==m.now)return;
    lastSecond=m.now;
    State before=timer.state;
    bool due=advance(&timer,&opt,m);
    if(due) {
        if(opt.sound) MessageBeep(MB_ICONASTERISK);
        if(!busy)showWidget(m);
        else refresh(m);
    } else if(force||timer.state==TIMING||timer.state!=before)refresh(m);
}

static void workInputs(HWND dlg) {
    BOOL enabled=IsDlgButtonChecked(dlg,ID_SHIFT)==BST_CHECKED;
    for(int i=ID_START;i<=ID_SAT;i++) {
        HWND ctrl=GetDlgItem(dlg,i);
        if(ctrl)EnableWindow(ctrl,enabled);
    }
}
static void showClock(HWND dlg,int id,int minutes){
    wchar_t field[16];
    StringCchPrintfW(field,LEN(field),L"%02d:%02d",minutes/60,minutes%60);
    SendDlgItemMessageW(dlg,id,EM_SETLIMITTEXT,5,0);
    SetDlgItemTextW(dlg,id,field);
}
static void invalid(HWND dlg,int id,const wchar_t *message){
    errorBox(dlg,message);
    SetFocus(GetDlgItem(dlg,id));
    if(id==ID_START||id==ID_END||id==ID_INTERVAL)
        SendDlgItemMessageW(dlg,id,EM_SETSEL,0,-1);
}
static bool readDialog(HWND dlg) {
    Options next=opt;
    wchar_t value[16];
    GetDlgItemTextW(dlg,ID_INTERVAL,value,LEN(value));
    next.interval=read_minutes(value);
    if(next.interval<1){
        invalid(dlg,ID_INTERVAL,L10N("Enter 1 to 120 minutes.","فاصله را بین ۱ تا ۱۲۰ دقیقه وارد کن."));
        return false;
    }
    next.sound=IsDlgButtonChecked(dlg,ID_SOUND)==BST_CHECKED;
    next.workOnly=IsDlgButtonChecked(dlg,ID_SHIFT)==BST_CHECKED;
    if(next.workOnly){
        GetDlgItemTextW(dlg,ID_START,value,LEN(value)); next.start=read_clock(value);
        GetDlgItemTextW(dlg,ID_END,value,LEN(value)); next.end=read_clock(value);
        if(next.start<0||next.end<0){
            invalid(dlg,next.start<0?ID_START:ID_END,L10N("Enter a time such as 07:30 or 16:00.","زمان را به شکل ۰۷:۳۰ یا ۱۶:۰۰ وارد کن."));
            return false;
        }
        if(next.start==next.end){
            invalid(dlg,ID_END,L10N("Choose a different end time.","ساعت شروع و پایان باید متفاوت باشند."));
            return false;
        }
        next.days=0;
        for(int i=0;i<7;i++)
            if(IsDlgButtonChecked(dlg,ID_SUN+i)==BST_CHECKED) next.days|=1<<i;
        if(!next.days){
            invalid(dlg,ID_MON,L10N("Choose at least one workday.","حداقل یک روز کاری را انتخاب کن."));
            return false;
        }
    }
    Moment now=clockNow();
    bool restart=next.interval!=opt.interval||next.workOnly!=opt.workOnly||
         next.start!=opt.start||next.end!=opt.end||next.days!=opt.days;
    opt=next;
    if(restart)start_timer(&timer,&opt,now);
    tick(now,true);saveOptions();
    return true;
}
static INT_PTR CALLBACK settingsProc(HWND dlg,UINT msg,WPARAM wp,LPARAM lp) {
    (void)lp;
    switch(msg){
    case WM_INITDIALOG:
        settings=dlg;
        SendDlgItemMessageW(dlg,ID_INTERVAL,EM_SETLIMITTEXT,3,0);
        SetDlgItemInt(dlg,ID_INTERVAL,(UINT)opt.interval,FALSE);
        CheckDlgButton(dlg,ID_SOUND,opt.sound?BST_CHECKED:BST_UNCHECKED);
        CheckDlgButton(dlg,ID_SHIFT,opt.workOnly?BST_CHECKED:BST_UNCHECKED);
        showClock(dlg,ID_START,opt.start); showClock(dlg,ID_END,opt.end);
        for(int i=0;i<7;i++)
            CheckDlgButton(dlg,ID_SUN+i,(opt.days & (1<<i))?BST_CHECKED:BST_UNCHECKED);
        workInputs(dlg);
        SetForegroundWindow(dlg);
        return TRUE;
    case WM_COMMAND:
        switch(LOWORD(wp)){
        case ID_SHIFT:workInputs(dlg);return TRUE;
        case IDOK:
            if(readDialog(dlg))EndDialog(dlg,IDOK);
            return TRUE;
        case IDCANCEL:EndDialog(dlg,IDCANCEL);return TRUE;
        }
        break;
    case WM_CLOSE:EndDialog(dlg,IDCANCEL);return TRUE;
    }
    return FALSE;
}
static void apply(int action) {
    Moment now=clockNow();
    tick(now,false);
    if(action==A_NONE||action==A_MENU)return;
    clearHover();
    switch(action){
    case A_DRINK: drink(&timer,&opt,now);saveOptions();break;
    case A_WAIT:snooze(&timer,now);break;
    case A_PAUSE:toggle_pause(&timer,&opt,now);break;
    case A_PREFS: {
        busy=true;
        INT_PTR result=DialogBoxParamW(module,MAKEINTRESOURCEW(opt.english?ID_PREFS_EN:ID_PREFS_FA),widget,settingsProc,0);
        busy=false;settings=NULL;
        if(result==-1) errorBox(widget,L10N("Unable to open settings.","تنظیمات باز نشد."));
        if(shuttingDown)return;
        now=clockNow();tick(now,true);
        break;
    }
    case A_LANGUAGE:opt.english=!opt.english;saveOptions();keepTray();break;
    case A_SMALL:case A_MEDIUM:case A_LARGE: {
        opt.size=action-A_SMALL;
        int prev=dims.cx;
        surface((int)GetDpiForWindow(widget));
        pos.x+=(prev-dims.cx)/2;
        keepOnMonitor();saveOptions();
        break;
    }
    case A_TEST:
        if(timer.state!=OFF)begin_interval(&timer,now,10,false);
        break;
    case A_HIDE:
        if(trayAdded){
            hidden=true;ShowWindow(widget,SW_HIDE);
            return;
        }
        break;
    case A_QUIT: DestroyWindow(widget);return;
    case A_SHOW: break;
    }
    showWidget(now);
}
static void popup(POINT pt) {
    if(settings){SetForegroundWindow(settings);return;}
    if(busy||shuttingDown)return;
    tick(clockNow(),false);
    clearHover();refresh(clockNow());
    HMENU menu=CreatePopupMenu(),sizes=CreatePopupMenu();
    if(!menu||!sizes){if(menu)DestroyMenu(menu);if(sizes)DestroyMenu(sizes);return;}
    wchar_t status[130];
    StringCchPrintfW(status,LEN(status),L10N("Today  ·  %d logged","امروز    %d بار آب خوردی"),timer.drinks);
    AppendMenuW(menu,MF_STRING|MF_GRAYED,0,status);
    if(timer.state!=OFF) {
        AppendMenuW(menu,MF_STRING,A_DRINK,L10N("I drank water","آب خوردم"));
        if(timer.state==DUE)AppendMenuW(menu,MF_STRING,A_WAIT,L10N("Remind me in 5 minutes","۵ دقیقه بعد یادآوری کن"));
        AppendMenuW(menu,MF_STRING,A_PAUSE,timer.state==PAUSED?L10N("Resume","ادامه"):L10N("Pause","توقف موقت"));
    }
    AppendMenuW(menu,MF_SEPARATOR,0,NULL);
    StringCchPrintfW(status,LEN(status),L10N("Settings  ·  %d min","تنظیمات    %d دقیقه"),opt.interval);
    AppendMenuW(menu,MF_STRING,A_PREFS,status);
    if(timer.state!=OFF)AppendMenuW(menu,MF_STRING,A_TEST,L10N("Test reminder in 10 seconds","آزمایش یادآوری در ۱۰ ثانیه"));
    AppendMenuW(sizes,MF_STRING,A_SMALL,L10N("Small","کوچک"));
    AppendMenuW(sizes,MF_STRING,A_MEDIUM,L10N("Medium","متوسط"));
    AppendMenuW(sizes,MF_STRING,A_LARGE,L10N("Large","بزرگ"));
    CheckMenuRadioItem(sizes,A_SMALL,A_LARGE,A_SMALL+opt.size,MF_BYCOMMAND);
    AppendMenuW(menu,MF_POPUP,(UINT_PTR)sizes,L10N("Glass size","اندازهٔ لیوان"));
    AppendMenuW(menu,MF_STRING,A_LANGUAGE,L10N("فارسی","English"));
    AppendMenuW(menu,MF_SEPARATOR,0,NULL);
    if(hidden) AppendMenuW(menu,MF_STRING,A_SHOW,L10N("Show glass","نمایش لیوان"));
    else if(trayAdded)AppendMenuW(menu,MF_STRING,A_HIDE,
        timer.state==PAUSED?L10N("Hide in tray","مخفی کردن در نوار وظیفه"):L10N("Hide until next reminder","مخفی کردن تا یادآوری بعدی"));
    AppendMenuW(menu,MF_STRING,A_QUIT,L10N("Exit SipGlass","خروج"));
    busy=true;
    SetForegroundWindow(widget);
    UINT flags=TPM_RETURNCMD|TPM_RIGHTBUTTON|TPM_NONOTIFY|TPM_WORKAREA;
    if(!opt.english)flags|=TPM_LAYOUTRTL|TPM_RIGHTALIGN;
    int choice=(int)TrackPopupMenuEx(menu,flags,pt.x,pt.y,widget,NULL);
    PostMessageW(widget,WM_NULL,0,0);
    DestroyMenu(menu);
    busy=false;
    if(shuttingDown)return;
    if(timer.state==DUE && hidden)showWidget(clockNow());
    if(choice)apply(choice);
}
static void mouseOver(HWND h,int x,int y) {
    if(busy||!dims.cx||!dims.cy)return;
    if(pressed){
        POINT p;GetCursorPos(&p);
        int dx=p.x-press.x,dy=p.y-press.y;
        if(!dragging && (abs(dx)>=GetSystemMetrics(SM_CXDRAG)||abs(dy)>=GetSystemMetrics(SM_CYDRAG))){
            dragging=true;hover=false;hot=A_NONE;refresh(clockNow());
        }
        if(dragging){
            pos.x=origin.x+dx;pos.y=origin.y+dy;
            SetWindowPos(h,NULL,pos.x,pos.y,0,0,SWP_NOSIZE|SWP_NOZORDER|SWP_NOACTIVATE);
            SetCursor(LoadCursorW(NULL,IDC_SIZEALL));
        }
        return;
    }
    int a=clicked(&timer,true,x*CW/dims.cx,y*CH/dims.cy);
    if(!hover||hot!=a){
        if(!hover) {
            TRACKMOUSEEVENT track={sizeof(track),TME_LEAVE,h,0};
            TrackMouseEvent(&track);
        }
        hover=true;hot=a;refresh(clockNow());
    }
}
static LRESULT CALLBACK winProc(HWND h, UINT msg, WPARAM wp, LPARAM lp) {
    if(restoreTray && msg==restoreTray && widget){
        trayAdded=false;keepTray();return 0;
    }
    switch(msg) {
    case REVEAL:
        if(settings)SetForegroundWindow(settings);
        else if(!busy)apply(A_SHOW);
        return 0;
    case TRAY_MSG:
        if(settings){SetForegroundWindow(settings);return 0;}
        if(busy)return 0;
        if(lp==WM_LBUTTONUP)apply(A_SHOW);
        else if(lp==WM_RBUTTONUP){POINT p;GetCursorPos(&p);popup(p);}
        return 0;
    case WM_MOUSEACTIVATE:return MA_NOACTIVATE;
    case WM_SETCURSOR:
        SetCursor(LoadCursorW(NULL,dragging?IDC_SIZEALL:IDC_HAND));return TRUE;
    case WM_TIMER:
        if(wp==PULSE)tick(clockNow(),false);
        return 0;
    case WM_TIMECHANGE:case WM_POWERBROADCAST:
        if(widget)tick(clockNow(),true);
        return TRUE;
    case WM_DISPLAYCHANGE:case WM_SETTINGCHANGE:
        if(widget&&canvas&&!dragging){keepOnMonitor();refresh(clockNow());}
        return 0;
    case WM_DPICHANGED:
        if(widget&&!changing&&canvas){
            RECT *r=(RECT*)lp;
            if(!dragging){pos.x=r->left;pos.y=r->top;}
            surface(LOWORD(wp));keepOnMonitor();refresh(clockNow());
        }
        return 0;
    case WM_MOUSEMOVE:mouseOver(h,GET_X_LPARAM(lp),GET_Y_LPARAM(lp));return 0;
    case WM_MOUSELEAVE:
        if(!pressed){clearHover();refresh(clockNow());}
        return 0;
    case WM_LBUTTONDOWN:
        if(!busy&&dims.cx&&dims.cy){
            pressed=clicked(&timer,hover,GET_X_LPARAM(lp)*CW/dims.cx,GET_Y_LPARAM(lp)*CH/dims.cy);
            origin=pos;dragging=false;GetCursorPos(&press);SetCapture(h);
        }
        return 0;
    case WM_LBUTTONUP:
        if(pressed){
            int a=pressed;
            bool moved=dragging;
            POINT p;GetCursorPos(&p);
            pressed=A_NONE; dragging=false;
            if(GetCapture()==h)ReleaseCapture();
            if(moved){clearHover();keepOnMonitor();refresh(clockNow());saveOptions();}
            else if(a==A_MENU)popup(p);
            else if(a==clicked(&timer,hover,GET_X_LPARAM(lp)*CW/dims.cx,GET_Y_LPARAM(lp)*CH/dims.cy))apply(a);
        }
        return 0;
    case WM_CAPTURECHANGED:
        if(pressed){ clearHover();keepOnMonitor();refresh(clockNow()); }
        return 0;
    case WM_RBUTTONUP:
        if(!pressed&&!busy){POINT p;GetCursorPos(&p);popup(p);}
        return 0;
    case WM_CLOSE:DestroyWindow(h);return 0;
    case WM_DESTROY:
        shuttingDown=true;
        KillTimer(h,PULSE);
        if(trayAdded)Shell_NotifyIconW(NIM_DELETE,&tray);
        PostQuitMessage(0);return 0;
    }
    return DefWindowProcW(h,msg,wp,lp);
}
int WINAPI wWinMain(HINSTANCE instance,HINSTANCE prev,LPWSTR cmd,int show){
    (void)prev;(void)cmd;(void)show;
    module=instance;
    HANDLE guard=CreateMutexW(NULL,FALSE,L"Local\\SipGlass.Widget.1");
    if(guard && GetLastError()==ERROR_ALREADY_EXISTS){
        HWND existing=NULL;
        for(int i=0;i<30&&!existing;i++){
            existing=FindWindowW(winClass,NULL);
            if(!existing)Sleep(50);
        }
        if(existing)PostMessageW(existing,REVEAL,0,0);
        CloseHandle(guard);return 0;
    }
    INITCOMMONCONTROLSEX common={sizeof(common),ICC_STANDARD_CLASSES};
    InitCommonControlsEx(&common);
    bool com=SUCCEEDED(CoInitializeEx(NULL,COINIT_APARTMENTTHREADED));
    loadOptions();
    icon=LoadIconW(instance,MAKEINTRESOURCEW(ID_APPICON));
    WNDCLASSW c={0};
    c.hInstance=instance;c.lpszClassName=winClass;c.lpfnWndProc=winProc;
    c.hIcon=icon;c.hCursor=LoadCursorW(NULL,IDC_HAND);
    int result=1;
    if(!com||!readAtlas()||!RegisterClassW(&c))goto fail;
    restoreTray=RegisterWindowMessageW(L"TaskbarCreated");
    widget=CreateWindowExW(WS_EX_LAYERED|WS_EX_TOPMOST|WS_EX_TOOLWINDOW|WS_EX_NOACTIVATE,
        winClass,appName,WS_POPUP,pos.x,pos.y,CW,CH,NULL,NULL,instance,NULL);
    if(!widget||!surface((int)GetDpiForWindow(widget)))goto fail;
    keepOnMonitor();
    Moment now=clockNow();
    advance(&timer,&opt,now);
    if(!refresh(now)||!SetTimer(widget,PULSE,400,NULL))goto fail;
    ShowWindow(widget,SW_SHOWNOACTIVATE);
    keepTray();
    MSG msg;
    while(GetMessageW(&msg,NULL,0,0)>0){TranslateMessage(&msg);DispatchMessageW(&msg);}
    result=0;
    goto cleanup;
fail:
    errorBox(NULL,L10N("Could not start the water reminder.","یادآور آب اجرا نشد."));
    if(widget)DestroyWindow(widget);
cleanup:
    freeSurface();free(atlas);
    if(com)CoUninitialize();
    if(guard)CloseHandle(guard);
    return result;
}
