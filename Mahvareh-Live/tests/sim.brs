function byId(id as string) as object
    return m[id]
end function
sub linkNodes()
    m.top.findNode=byId
    for i=0 to 11
        m.top["tile"+digits(i)].findNode=byId
    end for
end sub
sub frame()
    m.top.delete("saveprefs")
    m.top.delete("initialprefs")
    m.top.Delete("findnode")
    for i=0 to 11
        m.top["tile"+digits(i)].Delete("findnode")
    end for
    print FormatJson(m.top)
    linkNodes()
end sub
sub verify(condition as boolean, msg as string)
    if condition then print "OK " + msg else print "FAIL " + msg
end sub
sub keyPress(s as string)
    handled=onKeyEvent(s,true)
    if not handled then print "FAIL ignored " +s
end sub
sub main()
    m.top=ParseJson(ReadAsciiFile("pkg:/nodes.json"))
    linkNodes()
    m.db=ParseJson(ReadAsciiFile("pkg:/catalog.json"))
    setupGuide()
    m.top.localTime.text="8:45 PM"
    draw()
    frame()
    verify(m.rows.Count()=348 and m.rows[0].name="GEM Series","catalog")
    keyPress("options")
    verify(m.starred.Count()=1,"save star")
    m.top.initialPrefs = m.top.savePrefs
    m.starred=[]
    loadSettings()
    verify(m.starred.Count()=1 and m.starred[0].name="GEM Series","reload star from registry string")
    keyPress("right")
    keyPress("down")
    verify(m.cursor=4,"D-pad")
    keyPress("fastforward")
    verify(m.cursor=12,"fast forward")
    keyPress("rewind")
    verify(m.cursor=0,"rewind")
    keyPress("left")
    keyPress("down")
    frame()
    keyPress("OK")
    verify(m.rows[0].branch="genre","genre list")
    keyPress("OK")
    verify(m.rows.Count()=55 and m.chosen=1,"Movies and Series")
    frame()
    keyPress("back")
    selectSection(2)
    verify(m.rows.Count()=193 and m.rows[0].name="Canada","World TV")
    frame()
    selectSection(7)
    verify(m.rows.Count()=1,"favorites")
    keyPress("options")
    verify(m.rows.Count()=0 and m.cursor=0,"remove last favorite")
    frame()
    selectSection(0)
    runSearch("gEm")
    verify(m.rows.Count()>6 and m.rows[0].name="GEM Series","mixed case channel search")
    frame()
    runSearch("xyzxyzxyz")
    verify(m.rows.Count()=0,"empty search")
    keyPress("back")
    verify(m.rows.Count()=348,"clear search")
    for i=1 to 18
        remember(m.rows[i])
    end for
    selectSection(8)
    verify(m.rows.Count()=12 and sameChannel(m.rows[0],m.db.items[18]),"recent channels limited and ordered")
    selectSection(0)
    item = m.db.items[0]
    check = urlsFor(item,{"GEM Series":[item.urls[0],"https://example.com/a.m3u8"]})
    verify(check.Count()=3,"alternate URL deduplication")
    keyPress("up")
    verify(m.cursor=345,"last page up")
    frame()
    keyPress("down")
    verify(m.cursor=0,"wrap down")
    keyPress("back")
    verify(m.top.exitRequested,"exit")
    selectSection(3)
    verify(m.rows.Count()=58 and m.rows[0].media="radio","all radio stations")
    frame()
    keyPress("options")
    m.top.initialPrefs=m.top.savePrefs
    m.starred=[]
    loadSettings()
    verify(m.starred[0].media="radio","radio favorite after relaunch")
    selectSection(4)
    verify(m.rows.Count()=8 and m.rows[0].media="film","movie shelf")
    frame()
    selectSection(5)
    verify(m.rows.Count()=18 and m.rows[0].media="film","episode shelf")
    frame()
    selectSection(6)
    verify(m.rows[0].branch="pair","unpaired recorder")
    frame()
    selectSection(2)
    m.cursor=m.rows.Count()-1
    keyPress("OK")
    verify(m.rows.Count()>0 and m.sourceName<>"","global backup loaded from package")
    keyPress("back")
    verify(m.cursor=192,"return to global directory selection")
    verify(pairingCode("192.168.1.5 123456")<>invalid,"valid private pairing code")
    verify(pairingCode("10.0.0.4:123456")<>invalid,"pair with colon")
    verify(pairingCode("8.8.8.8:123456")=invalid,"reject external address")
    verify(pairingCode("10.0.5.256:123456")=invalid,"reject invalid address")
    verify(pairingCode("192.168.3.3:465")=invalid,"reject incomplete PIN")
end sub
