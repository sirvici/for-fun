function pairingCode(raw as string) as dynamic
    clean = raw.Trim().Replace(" ",":")
    bits = clean.Split(":")
    if bits.Count() <> 2 then return invalid
    digitsOnly = CreateObject("roRegex","^[0-9]+$","")
    if not digitsOnly.IsMatch(bits[1]) or Len(bits[1]) <> 6 then return invalid
    parts = bits[0].Split(".")
    if parts.Count() <> 4 then return invalid
    for each part in parts
        if not digitsOnly.IsMatch(part) or Len(part)>3 then return invalid
        if Val(part)>255 or digits(Int(Val(part)))<>part then return invalid
    end for
    privateNet = parts[0]="10" or (parts[0]="192" and parts[1]="168") or (parts[0]="172" and Val(parts[1])>=16 and Val(parts[1])<=31)
    if not privateNet then return invalid
    return {host:bits[0],pin:bits[1]}
end function

sub pairComputer()
    if m.keyboard <> invalid or m.homeJob <> invalid then return
    m.pairMode = true
    m.keyboard = CreateObject("roSGNode","KeyboardDialog")
    m.keyboard.title = "Enter the code shown in Mahvareh Home"
    m.keyboard.message = "Type the computer address, a space, then the six digits."
    m.keyboard.buttons = ["Connect","Cancel"]
    m.keyboard.ObserveField("buttonSelected","submitSearch")
    m.keyboard.ObserveField("wasClosed","searchClosed")
    m.top.dialog = m.keyboard
end sub

sub submitPair(raw as string)
    code = pairingCode(raw)
    if code = invalid
        toast("Check address and code")
        return
    end if
    m.connecting = code.host
    sendHome({action:"pair",pin:code.pin})
end sub

sub sendHome(payload as object)
    if m.homeJob <> invalid
        if m.playing then showInfo("Recorder is busy") else toast("Please wait")
        return
    end if
    ip = m.pc.host
    if payload.action="pair"
        ip = m.connecting
    else
        payload.key = m.pc.key
    end if
    if ip = "" then return
    m.homeAction = payload.action
    m.homeJob = CreateObject("roSGNode","HomeRequest")
    m.homeJob.hostIP = ip
    m.homeJob.payload = payload
    m.homeJob.ObserveField("result","homeResponse")
    m.homeJob.control = "RUN"
    if m.playing then showInfo("Contacting recorder") else toast("Contacting computer")
end sub

sub queryShelf()
    if m.pc.host="" or m.homeJob<>invalid then return
    actions = ["movies","episodes","recordings"]
    sendHome({action:actions[m.chosen-4]})
end sub

sub homeResponse()
    if m.homeJob=invalid then return
    data=m.homeJob.result
    m.homeJob.UnobserveField("result")
    m.homeJob=invalid
    action=m.homeAction
    if data.ok and action="pair"
        if data.key=invalid then return
        m.pc={host:m.connecting,key:data.key}
        m.library={movies:[],episodes:[],recordings:[]}
        persist()
    end if
    if data.ok then m.active=data.active
    notify = data.message
    if data.ok and (action="movies" or action="episodes" or action="recordings")
        shelf=[]
        if type(data.items)="roArray"
            for each file in data.items
                if file.path<>invalid and file.name<>invalid
                    if Left(file.path,7)="/media/"
                        url="http://"+m.pc.host+":9734"+file.path
                        pretty="My movies"
                        if action="episodes" then pretty="My episodes"
                        if action="recordings" then pretty="Recording"
                        label=file.name
                        if action="recordings" and Len(label)>22
                            pretty=Left(label,16).Replace(".",":")
                            label=Mid(label,23)
                        end if
                        shelf.Push({name:label,genre:pretty,mark:"MY",media:file.kind,personal:true,urls:[url]})
                    end if
                end if
            end for
        end if
        m.library[action]=shelf
        if m.chosen>=4 and m.chosen<=6 and not m.playing
            if m.searchTerm="" then loadShelf()
            draw()
        end if
    else if data.ok and not m.playing and m.chosen>=4 and m.chosen<=6
        loadShelf()
        draw()
        queryShelf()
    end if
    if notify<>""
        if m.playing then showInfo(notify) else toast(notify)
    end if
end sub

sub loadShelf()
    m.rows=[]
    if m.chosen=4
        m.rows.Append(m.library.movies)
        m.rows.Append(m.db.movies)
    else if m.chosen=5
        m.rows.Append(m.library.episodes)
        m.rows.Append(m.db.episodes)
    else
        if m.active<>""
            m.rows.Push({name:"Stop recording",genre:m.active,mark:"REC",branch:"stop",shade:6})
        end if
        if m.pc.host <> ""
            m.rows.Push({name:"Refresh",genre:"Recordings",mark:"TV",branch:"refresh",shade:3})
        end if
        title="Pair computer"
        note="Mahvareh Home"
        if m.pc.host<>""
            title="Change computer"
            note=m.pc.host
        end if
        m.rows.Push({name:title,genre:note,mark:"PC",branch:"pair",shade:2})
        m.rows.Append(m.library.recordings)
        if m.pc.host<>""
            m.rows.Push({name:"Disconnect",genre:"Forget computer",mark:"PC",branch:"disconnect",shade:8})
        end if
    end if
    if m.cursor>=m.rows.Count() then m.cursor=0
end sub

sub recordingKey()
    if m.pc.host=""
        showInfo("Pair a computer in Recordings first")
    else if m.active<>""
        sendHome({action:"stop"})
    else if m.failed or m.buffering
        showInfo("Wait for playback before recording")
    else
        category="tv"
        if m.station.media="radio" then category="radio"
        sendHome({action:"start",name:m.station.name,url:m.candidates[m.sourceIndex],media:category})
    end if
end sub
