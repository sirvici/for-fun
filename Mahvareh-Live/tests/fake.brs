function dummyVideo(tag as string) as object
    return {kind:tag,setHttpAgent:noop1,observeField:noop2,unobserveField:noop1}
end function
sub noop1(arg as dynamic)
end sub
sub noop2(arg as dynamic, cb as string)
end sub
sub main()
    m.top=ParseJson(ReadAsciiFile("pkg:/nodes.json"))
    linkNodes()
    m.db=ParseJson(ReadAsciiFile("pkg:/catalog.json"))
    setupGuide()
    m.top.setFocus=noop1
    m.top.playerHolder={createChild:dummyVideo,removeChild:noop1}
    keyPress("OK")
    verify(m.playing and m.video.kind="Video" and m.video.control="play","OK launches video")
    verify(m.video.content.streamFormat="hls" and m.video.content.live and m.video.content.url=m.station.urls[0],"HLS live metadata")
    verify(m.watchdog.control="start" and m.recent.Count()=0,"buffering watchdog and no false recent")
    m.video.state="error"
    videoState()
    verify(m.sourceIndex=1 and m.video.content.url=m.station.urls[1],"failover after stream error")
    m.video.state="playing"
    videoState()
    verify(m.recent.Count()=1 and m.recent[0].name="GEM Series" and m.watchdog.control="stop","history starts at playback")
    m.video.state="buffering"
    videoState()
    verify(m.watchdog.control="start","timeout after stall")
    tryNext()
    verify(m.failed and m.video=invalid and m.top.playerNote.visible,"end of sources")
    keyPress("OK")
    verify(not m.failed and m.sourceIndex=0,"OK retries")
    keyPress("right")
    verify(m.sourceIndex=1 and m.video.content.url=m.station.urls[1],"manual switch")
    keyPress("down")
    verify(m.station.name="MBC Persia" and m.sourceIndex=0,"next channel")
    keyPress("up")
    verify(m.station.name="GEM Series","previous channel")
    keyPress("options")
    verify(m.starred.Count()=1,"save while watching")
    m.video.state="playing"
    keyPress("play")
    verify(m.video.control="pause","pause")
    m.video.state="paused"
    keyPress("play")
    verify(m.video.control="resume","resume")
    keyPress("back")
    verify(not m.playing and m.top.guide.visible and m.video=invalid,"stop and return to guide")
    keyPress("down")
    keyPress("right")
    keyPress("right")
    keyPress("OK")
    keyPress("back")
    verify(m.cursor=5 and m.rows[m.cursor].name="AVA Family","restore selection")
    selectSection(7)
    keyPress("OK")
    keyPress("options")
    keyPress("back")
    verify(m.rows.Count()=0 and m.cursor=0,"remove playing channel from favorites")
    selectSection(2)
    m.sourceName="Canada"
    m.regionRows=[{name:"Test 1",genre:"Movie",urls:["https://example.com/1.m3u8"],mark:"T1"},{name:"Test 2",genre:"News",urls:["https://example.com/2.m3u8"],mark:"T2"}]
    m.rows=m.regionRows
    runSearch("news")
    verify(m.rows.Count()=1 and m.rows[0].name="Test 2","search within country")
    keyPress("options")
    m.top.initialPrefs=m.top.savePrefs
    m.starred=[]
    loadSettings()
    verify(m.starred.Count()=1 and m.starred[0].urls[0]="https://example.com/2.m3u8","persist world favorite")
    keyPress("back")
    keyPress("back")
    verify(inDirectory() and m.cursor=0,"return to countries")
    selectSection(3)
    keyPress("OK")
    verify(m.video.kind="Audio" and m.video.content.live,"radio uses audio node")
    verify(m.top.audioArt.visible,"radio title card")
    m.video.state="error"
    videoState()
    verify(m.video.content.streamFormat="aac","radio fallback format")
    keyPress("back")
    selectSection(4)
    keyPress("OK")
    verify(not m.video.content.live and m.video.content.streamFormat="mp4","on demand movie")
    m.video.duration=120
    m.video.position=8
    m.video.state="playing"
    videoState()
    keyPress("fastforward")
    verify(m.video.seek=38,"seek forward in movie")
    keyPress("rewind")
    verify(m.video.seek=0,"seek constrained to start")
    m.video.state="finished"
    videoState()
    verify(not m.playing,"end of movie returns to shelf")
    selectSection(5)
    keyPress("OK")
    verify(not m.live and m.station.name="Judex  /  Ep. 1","play episode")
    keyPress("back")
    selectSection(0)
    keyPress("OK")
    m.video.state="playing"
    videoState()
    keyPress("fastforward")
    verify(Instr(1,m.top.playerMode.text,"PAIR")>0,"record without pairing explains next step")
    keyPress("back")
    selectSection(6)
    m.pc={host:"192.168.1.20",key:"test"}
    m.homeJob={result:{ok:true,active:"",message:"",items:[{name:"2026-12-25 09.30.14 - Sample",path:"/media/abc/test/index.m3u8",kind:"film"}]},unobserveField:noop1}
    m.homeAction="recordings"
    homeResponse()
    verify(m.rows[2].personal and m.rows[2].name="Sample","decode recorder shelf")
    m.cursor=2
    keyPress("OK")
    verify(m.video.content.url="http://192.168.1.20:9734/media/abc/test/index.m3u8" and not m.live,"recording replay")
    keyPress("down")
    verify(m.cursor=2,"skip directory controls while playing")
    keyPress("back")
    verify(mediaFormat("https://example.com/show.mpd",false)="dash","DASH")
    verify(mediaFormat("rtmp://example.com/show",false)="","non-native protocol blocked")
end sub
