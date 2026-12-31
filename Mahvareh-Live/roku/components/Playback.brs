function mediaFormat(u as string, audio as boolean) as string
    clean=LCase(u.Split("?")[0])
    if Left(clean,8)<>"https://" and Left(clean,7)<>"http://" then return ""
    denied=CreateObject("roRegex","^https?://(localhost|127[.]|10[.]|192[.]168[.]|169[.]254[.]|172[.](1[6-9]|2[0-9]|3[0-1])[.]|0[.]|[^/]*@)","i")
    if denied.IsMatch(clean) and m.station.personal<>true then return ""
    if Instr(1,clean,".m3u8")>0 then return "hls"
    if Right(clean,4)=".mpd" then return "dash"
    if Right(clean,4)=".mkv" then return "mkv"
    if Right(clean,4)=".flv" then return ""
    if Right(clean,4)=".mp3" then return "mp3"
    if Right(clean,4)=".mp4" or Right(clean,4)=".m4v" or Right(clean,4)=".mov" or Right(clean,4)=".m4a" then return "mp4"
    if Right(clean,4)=".aac" then return "aac"
    if audio then return "mp3"
    return "hls"
end function

sub askForAge()
    m.confirm=CreateObject("roSGNode","Dialog")
    m.confirm.title="Restricted channel"
    m.confirm.message="Confirm you are 18 or older to unlock marked channels for this session."
    m.confirm.buttons=["Cancel","I am 18 or older"]
    m.confirm.ObserveField("buttonSelected","chooseAge")
    m.confirm.ObserveField("wasClosed","ageClosed")
    m.top.dialog=m.confirm
end sub

sub chooseAge()
    if m.confirm=invalid then return
    m.adultOK=(m.confirm.buttonSelected=1)
    m.confirm.close=true
end sub

sub ageClosed()
    if m.confirm=invalid then return
    m.confirm.UnobserveField("buttonSelected")
    m.confirm.UnobserveField("wasClosed")
    m.confirm=invalid
    m.top.SetFocus(true)
    if m.adultOK then startChannel()
end sub

sub startChannel()
    if m.rows[m.cursor].mature=true and not m.adultOK
        if m.playing then leavePlayer()
        askForAge()
        return
    end if
    m.playing = true
    m.station = m.rows[m.cursor]
    m.live = m.station.media<>"film" and m.station.media<>"sound"
    m.audioOnly = m.station.media="radio" or m.station.media="sound"
    m.top.FindNode("audioArt").visible=m.audioOnly
    m.top.FindNode("dialTitle").text=m.station.name
    if m.live then m.top.FindNode("dialKind").text="Live radio" else m.top.FindNode("dialKind").text="Audio recording"
    m.candidates = urlsFor(m.station,m.updates)
    m.sourceIndex = 0
    m.tryAAC=false
    m.didPlay = false
    m.top.FindNode("guide").visible = false
    m.top.FindNode("playback").visible = true
    m.top.FindNode("station").text = m.station.name
    if m.station.fullTitle<>invalid then m.top.FindNode("station").text=m.station.fullTitle
    m.top.SetFocus(true)
    tune()
end sub

sub releasePlayer()
    m.watchdog.control = "stop"
    m.hideTimer.control = "stop"
    if m.video = invalid then return
    m.video.UnobserveField("state")
    m.video.control = "stop"
    m.video.content = invalid
    m.top.FindNode("playerHolder").RemoveChild(m.video)
    m.video = invalid
end sub

sub tune()
    releasePlayer()
    m.failed = false
    m.buffering = true
    m.top.FindNode("black").visible = false
    showInfo("Connecting")
    nodeKind="Video"
    if m.audioOnly then nodeKind="Audio"
    fmt=mediaFormat(m.candidates[m.sourceIndex],m.audioOnly)
    if fmt=""
        tryNext()
        return
    end if
    if m.tryAAC then fmt="aac"
    player = m.top.FindNode("playerHolder").CreateChild(nodeKind)
    if player = invalid
        unavailable()
        return
    end if
    m.video = player
    if not m.audioOnly
        player.width=1920
        player.height=1080
        player.enableUI=false
    end if
    agent = CreateObject("roHttpAgent")
    agent.SetCertificatesFile("common:/certs/ca-bundle.crt")
    player.SetHttpAgent(agent)
    content = CreateObject("roSGNode","ContentNode")
    content.title = m.station.name
    content.streamFormat = fmt
    content.live = m.live
    content.url = m.candidates[m.sourceIndex]
    player.content = content
    player.ObserveField("state","videoState")
    m.watchdog.control = "start"
    player.control = "play"
end sub

sub videoState()
    if m.video = invalid or not m.playing then return
    state = m.video.state
    if state = "playing"
        m.watchdog.control = "stop"
        m.buffering = false
        if not m.didPlay
            m.didPlay = true
            remember(m.station)
        end if
        playingInfo()
    else if state = "buffering"
        if not m.buffering
            m.buffering = true
            m.watchdog.control = "start"
        end if
        showInfo("Buffering")
    else if state = "paused"
        m.buffering = false
        m.watchdog.control = "stop"
        showInfo("Paused")
    else if state="finished" and not m.live
        leavePlayer()
    else if state = "error" or state = "finished" or state = "stopped"
        tryNext()
    end if
end sub

sub tryNext()
    if not m.playing or m.failed then return
    if m.audioOnly and not m.tryAAC and not m.didPlay
        if mediaFormat(m.candidates[m.sourceIndex],true)="mp3"
            m.tryAAC=true
            tune()
            return
        end if
    end if
    m.tryAAC=false
    m.sourceIndex = m.sourceIndex + 1
    if m.sourceIndex < m.candidates.Count()
        tune()
    else
        unavailable()
    end if
end sub

sub unavailable()
    releasePlayer()
    m.failed = true
    m.buffering = false
    m.top.FindNode("black").visible = true
    showInfo("Stream unavailable")
end sub

function timeLabel(seconds as integer) as string
    if seconds<0 then seconds=0
    return digits(Int(seconds/60))+":"+Right("0"+digits(seconds mod 60),2)
end function

sub playingInfo()
    if m.live
        if m.active<>"" then showInfo("Recording   /   "+m.active) else showInfo("Live")
    else
        label="On demand"
        if m.station.personal=true then label="Personal media"
        if m.video<>invalid
            if m.video.position<>invalid then label=label+"    /    "+timeLabel(Int(m.video.position))
            if m.video.duration<>invalid
                if m.video.duration>0 then label=label+" of "+timeLabel(Int(m.video.duration))
            end if
        end if
        showInfo(label)
    end if
end sub

sub showInfo(message as string)
    m.hideTimer.control = "stop"
    m.top.FindNode("playerNote").visible = true
    count = m.candidates.Count()
    details = UCase(message)
    help="Up / Down   Channel        OK   Info        Back   Guide"
    rec="        FF   Record"
    if m.active<>"" then rec="        FF   Stop recording"
    if m.failed
        help = "OK   Retry         Up / Down   Change channel         Back   Guide"
        details = "STREAM UNAVAILABLE    /    Check your connection or choose another source."
        if mediaFormat(m.candidates[0],m.audioOnly)="" then details="Unsupported address or format on Roku"
    else
        if count > 1
            details = details + "    /    SOURCE " + digits(m.sourceIndex+1) + " OF " + digits(count)
            help = "Up / Down   Channel         Right   Next source         OK   Info         Back   Guide"
        end if
        if m.live
            help=help+rec
        else
            help="Left / Right   Seek 30s         Play   Pause or resume         OK   Info         Back   Guide"
        end if
        if not m.buffering and message <> "Paused" and not m.audioOnly then m.hideTimer.control = "start"
    end if
    m.top.FindNode("playerMode").text = details
    m.top.FindNode("playerKeys").text = help
end sub

sub hideInfo()
    if not m.failed and not m.buffering and not m.audioOnly then m.top.FindNode("playerNote").visible = false
end sub

sub leavePlayer()
    m.playing = false
    releasePlayer()
    m.top.FindNode("playback").visible = false
    if m.chosen = 7 or m.chosen = 8
        copySaved()
        i = posInList(m.rows,m.station)
        if i >= 0 then m.cursor = i
    end if
    m.top.FindNode("guide").visible = true
    m.top.SetFocus(true)
    draw()
end sub

function playerKey(key as string) as boolean
    if key = "back"
        leavePlayer()
    else if key = "up" or key = "down"
        n = m.rows.Count()
        stepBy = 1
        if key = "up" then stepBy = n-1
        dest=m.cursor
        for j=1 to n
            dest=(dest+stepBy) mod n
            if m.rows[dest].branch=invalid and (m.rows[dest].mature<>true or m.adultOK) then exit for
        end for
        if dest<>m.cursor
            m.cursor=dest
            startChannel()
        end if
    else if m.live and key="fastforward"
        recordingKey()
    else if not m.live and (key="fastforward" or key="rewind" or key="right" or key="left")
        if m.video<>invalid and not m.buffering
            if m.video.position<>invalid
                delta=30
                if key="left" or key="rewind" then delta=-30
                target=m.video.position+delta
                if target<0 then target=0
                if m.video.duration<>invalid
                    if m.video.duration>1 and target>=m.video.duration then target=m.video.duration-1
                end if
                m.video.seek=target
                showInfo("Seek    /    "+timeLabel(Int(target)))
            end if
        end if
    else if key = "right" or key = "left"
        if m.candidates.Count() > 1
            delta = 1
            if key = "left" then delta = m.candidates.Count()-1
            if m.failed then m.sourceIndex = 0
            m.tryAAC=false
            m.sourceIndex = (m.sourceIndex+delta) mod m.candidates.Count()
            tune()
        end if
    else if (key = "play" or key = "ok" or key = "replay") and m.failed
        startChannel()
    else if key = "play"
        if m.video <> invalid
            if m.video.state = "playing"
                m.video.control = "pause"
            else if m.video.state = "paused"
                m.video.control = "resume"
            end if
        end if
    else if key = "ok"
        if m.top.FindNode("playerNote").visible and not m.audioOnly
            hideInfo()
        else
            playingInfo()
        end if
    else if key = "replay"
        startChannel()
    else if key = "options" or key = "info"
        if not m.failed then showInfo(toggleFavorite(m.station))
    else
        return false
    end if
    return true
end function
