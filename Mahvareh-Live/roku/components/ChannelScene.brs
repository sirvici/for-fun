sub init()
    m.top.backgroundURI = ""
    m.top.backgroundColor = "0x0A1020FF"
    m.db = ParseJson(ReadAsciiFile("pkg:/catalog.json"))
    setupGuide()
    m.top.ObserveField("initialPrefs","loadSettings")
    m.top.ObserveField("saveFailed","saveError")
    m.top.ObserveField("compactArtwork","compact")
    m.top.SetFocus(true)
    m.clock = m.top.FindNode("clockTimer")
    m.clock.ObserveField("fire","setClock")
    m.clock.control = "start"
    setClock()
    m.toastTimer.ObserveField("fire","clearStatus")
    m.regionTimer.ObserveField("fire","regionTimeout")
    m.watchdog.ObserveField("fire","tryNext")
    m.hideTimer.ObserveField("fire","hideInfo")
    draw()
    m.launchTimer = m.top.FindNode("launchTimer")
    m.launchTimer.ObserveField("fire","guideReady")
    m.launchTimer.control = "start"
end sub

sub setupGuide()
    m.labels = ["Persian TV","Live Genres","World TV","Radio","Movies","Episodes","Recordings","Favorites","Recent","Search"]
    m.library = {movies:[],episodes:[],recordings:[]}
    m.pc = {host:"",key:""}
    m.homeJob = invalid
    m.active = ""
    m.pairMode = false
    m.adultOK = false
    m.beforeSearch = invalid
    m.searchTerm = ""
    for each row in m.db.items
        row.home = true
    end for
    m.byName = indexByName(m.db.items)
    for each subset in [m.db.radio,m.db.movies,m.db.episodes]
        for each item in subset
            if item.radioKey<>invalid then item.memo=item.radioKey else item.memo=item.archiveKey
            m.byName[item.memo]=item
        end for
    end for
    m.starred = []
    m.recent = []
    m.updates = {}
    m.menu = false
    m.playing = false
    m.waiting = false
    m.video = invalid
    m.regionJob = invalid
    m.regionTimer = m.top.FindNode("worldWait")
    m.toastTimer = m.top.FindNode("toastTimer")
    m.watchdog = m.top.FindNode("watchdog")
    m.hideTimer = m.top.FindNode("hideTimer")
    m.chosen = 0
    m.nav = 0
    m.cursor = 0
    m.regionCursor = 0
    m.searchTerm = ""
    m.sourceName = ""
    m.regionRows = []
    m.rows = m.db.items
    m.keyboard = invalid
    m.hint = "Left for menu"
    m.header = m.labels[0]
end sub

sub guideReady()
    m.top.signalBeacon("AppLaunchComplete")
    if m.top.compactArtwork then return
    m.refreshJob = CreateObject("roSGNode","ChannelFetch")
    m.refreshJob.ObserveField("result","refreshed")
    m.refreshJob.control = "RUN"
end sub

sub refreshed()
    if m.refreshJob = invalid then return
    incoming = m.refreshJob.result
    m.refreshJob.UnobserveField("result")
    m.refreshJob = invalid
    if incoming.ok then m.updates = incoming.updates
end sub

sub compact()
    if not m.top.compactArtwork then return
    m.top.FindNode("sky").uri = ""
    m.updates = {}
    if m.refreshJob <> invalid
        m.refreshJob.UnobserveField("result")
        m.refreshJob.control = "STOP"
        m.refreshJob = invalid
    end if
end sub

sub setClock()
    local = CreateObject("roDateTime")
    local.ToLocalTime()
    hr = local.GetHours()
    suffix = " AM"
    if hr >= 12 then suffix = " PM"
    hr = hr mod 12
    if hr = 0 then hr = 12
    m.top.FindNode("localTime").text = digits(hr) + ":" + Right("0"+digits(local.GetMinutes()),2) + suffix
end sub

sub loadSettings()
    prefs = ParseJson(m.top.initialPrefs)
    if type(prefs) <> "roAssociativeArray" then return
    if type(prefs.pc)="roAssociativeArray"
        if prefs.pc.host<>invalid and prefs.pc.key<>invalid
            if pairingCode(prefs.pc.host+":123456")<>invalid then m.pc=prefs.pc
        end if
    end if
    m.starred = restoreList(prefs.favorites,m.byName)
    m.recent = restoreList(prefs.recent,m.byName)
    draw()
end sub

function persist() as boolean
    packed = FormatJson({pc:m.pc,favorites:snapshot(m.starred),recent:snapshot(m.recent)})
    while Len(packed) > 9300 and m.recent.Count() > 0
        m.recent.pop()
        packed = FormatJson({pc:m.pc,favorites:snapshot(m.starred),recent:snapshot(m.recent)})
    end while
    if Len(packed) > 9300 then return false
    m.top.savePrefs = packed
    return true
end function

sub saveError()
    toast("Storage unavailable")
end sub

sub remember(item as object)
    if item.personal=true or item.mature=true then return
    i = posInList(m.recent,item)
    if i >= 0 then m.recent.Delete(i)
    m.recent.Unshift(item)
    if m.recent.Count() > 12 then m.recent.Pop()
    persist()
end sub

function toggleFavorite(item as object) as string
    if item.personal=true or item.branch<>invalid or item.mature=true then return "Unavailable for this item"
    i = posInList(m.starred,item)
    if i >= 0
        m.starred.Delete(i)
        persist()
        return "Removed from favorites"
    end if
    m.starred.Unshift(item)
    if not persist()
        m.starred.Shift()
        return "Favorites full"
    end if
    return "Added to favorites"
end function

sub toast(message as string)
    m.top.FindNode("status").text = message
    m.toastTimer.control = "stop"
    m.toastTimer.control = "start"
end sub

sub clearStatus()
    m.top.FindNode("status").text = m.hint
end sub

sub selectSection(n as integer)
    if n=9
        openSearch()
        return
    end if
    cancelRegion()
    m.sourceName = ""
    m.regionRows = []
    m.searchTerm = ""
    m.chosen = n
    m.nav = n
    m.cursor = 0
    m.menu = false
    m.header = m.labels[n]
    m.beforeSearch=invalid
    if n=0
        m.rows=m.db.items
    else if n=1
        m.rows=m.db.genres
    else if n=2
        m.rows=m.db.world
    else if n=3
        m.rows=m.db.radio
    else if n>=4 and n<=6
        loadShelf()
    else
        copySaved()
    end if
    draw()
    if n>=4 and n<=6 then queryShelf()
end sub

sub copySaved()
    m.rows = []
    if m.chosen = 7 then m.rows.Append(m.starred) else m.rows.Append(m.recent)
    if m.cursor >= m.rows.Count() then m.cursor = m.rows.Count()-1
    if m.cursor < 0 then m.cursor = 0
end sub

sub openSearch()
    if m.keyboard <> invalid then return
    if m.waiting then return
    m.keyboard = CreateObject("roSGNode","KeyboardDialog")
    m.pairMode=false
    m.keyboard.title = "Search TV, radio and movies"
    if m.chosen=2 and m.sourceName="" then m.keyboard.title="Search countries and genres"
    if m.sourceName <> "" then m.keyboard.title = "Search " + m.sourceName
    m.keyboard.buttons = ["Search","Cancel"]
    m.keyboard.text = m.searchTerm
    m.keyboard.ObserveField("buttonSelected","submitSearch")
    m.keyboard.ObserveField("wasClosed","searchClosed")
    m.top.dialog = m.keyboard
end sub

sub submitSearch()
    if m.keyboard = invalid then return
    if m.keyboard.buttonSelected = 0
        if m.pairMode
            submitPair(m.keyboard.text)
        else
            runSearch(m.keyboard.text.Trim())
        end if
    end if
    m.keyboard.close = true
end sub

sub searchClosed()
    if m.keyboard = invalid then return
    m.keyboard.UnobserveField("buttonSelected")
    m.keyboard.UnobserveField("wasClosed")
    m.keyboard = invalid
    m.top.SetFocus(true)
end sub

sub runSearch(query as string)
    m.menu=false
    if query=""
        if m.beforeSearch<>invalid
            snapshotState=m.beforeSearch
            m.rows=snapshotState.rows
            m.header=snapshotState.heading
            m.cursor=snapshotState.cursor
            m.chosen=snapshotState.section
            m.nav=m.chosen
            m.beforeSearch=invalid
            m.searchTerm=""
        end if
        draw()
        return
    end if
    if m.beforeSearch=invalid
        m.beforeSearch={rows:m.rows,heading:m.header,cursor:m.cursor,section:m.chosen}
    end if
    m.searchTerm=Left(query,42)
    m.chosen=9
    m.nav=9
    m.cursor=0
    m.header="Search  /  "+m.searchTerm
    source=[]
    if m.sourceName<>"" or m.beforeSearch.section=2
        source=m.beforeSearch.rows
    else
        for each subset in [m.db.items,m.db.radio,m.db.movies,m.db.episodes,m.library.movies,m.library.episodes,m.library.recordings]
            source.Append(subset)
        end for
    end if
    m.rows=getChannels(source,"",m.searchTerm)
    draw()
end sub

sub openRegion(item as object)
    cancelRegion()
    if m.chosen=9
        m.beforeSearch=invalid
        m.searchTerm=""
        m.chosen=2
        m.nav=2
        m.cursor=0
    end if
    m.sourceName=item.name
    m.header=item.name
    m.regionCursor=m.cursor
    m.regionItem=item
    m.cursor=0
    if item.branch="genre"
        m.rows=getChannels(m.db.items,item.name,"")
    else
        m.rows=ParseJson(ReadAsciiFile("pkg:/feeds/"+item.local+".json"))
        if type(m.rows)<>"roArray" then m.rows=[]
    end if
    m.regionRows=m.rows
    draw()
    if item.branch<>"world" then return
    if item.feeds.Count()=0 then return
    m.regionJob=CreateObject("roSGNode","ChannelFetch")
    m.regionJob.regionalFeeds=item.feeds
    m.regionJob.ObserveField("result","onRegion")
    m.regionTimer.control="start"
    m.regionJob.control="RUN"
end sub

sub cancelRegion()
    m.regionTimer.control = "stop"
    if m.regionJob <> invalid
        m.regionJob.UnobserveField("result")
        m.regionJob.control = "STOP"
        m.regionJob = invalid
    end if
    m.waiting = false
end sub

sub regionTimeout()
    cancelRegion()
    draw()
end sub

sub onRegion()
    if m.regionJob = invalid then return
    answer = m.regionJob.result
    m.regionJob.UnobserveField("result")
    m.regionJob = invalid
    m.regionTimer.control = "stop"
    m.waiting = false
    if m.chosen<>2 or not answer.ok then return
    known={}
    for each row in m.regionRows
        for each link in row.urls
            known[link]=true
        end for
    end for
    for each row in answer.rows
        if not known.DoesExist(row.urls[0]) then m.regionRows.Push(row)
    end for
    m.rows=m.regionRows
    if not m.playing then draw()
end sub

function inDirectory() as boolean
    if m.rows.Count()=0 then return false
    return m.rows[m.cursor].branch<>invalid
end function

sub draw()
    total = m.rows.Count()
    base = pageBase(m.cursor)
    small = Len(m.header)>19
    m.top.FindNode("heading").visible = not small
    m.top.FindNode("headingSmall").visible = small
    m.top.FindNode("heading").text = m.header
    m.top.FindNode("headingSmall").text = m.header
    tag = "LIVE TV    /    " + digits(total) + " CHANNELS"
    if total = 1 then tag = "LIVE TV    /    1 CHANNEL"
    if m.chosen=1 and m.sourceName="" then tag="LIVE TV    /    GENRES"
    if m.chosen=2 and m.sourceName="" then tag="BROWSE    /    COUNTRIES AND GENRES"
    if m.chosen=3 then tag="LISTEN    /    "+digits(total)+" STATIONS"
    if m.chosen=4 or m.chosen=5 then tag="ON DEMAND    /    "+digits(total)+" TITLES"
    if m.chosen=6
        tag="MAHVAREH HOME    /    PERSONAL LIBRARY"
        if m.active<>"" then tag="RECORDING    /    "+UCase(m.active)
    end if
    if m.chosen>=7 then tag="LIBRARY    /    "+digits(total)+" ITEMS"
    m.top.FindNode("eyebrow").text = tag
    for i=0 to 9
        k = digits(i)
        bg = m.top.FindNode("navBg"+k)
        pic = m.top.FindNode("navPic"+k)
        txt = m.top.FindNode("navText"+k)
        state = "off"
        txt.color = "0xADBBD1FF"
        if i = m.chosen
            state = "on"
            txt.color = "0x62EFCFFF"
        end if
        if m.menu and i = m.nav
            state = "focus"
            txt.color = "0x0A1020FF"
        end if
        bg.visible = state <> "off"
        if bg.visible then bg.uri = "pkg:/images/nav_"+state+".png"
        pic.uri = "pkg:/images/nav"+k+"_"+state+".png"
    end for
    for j=0 to 11
        cell = m.top.FindNode("tile"+digits(j))
        i = base+j
        cell.visible = i < total
        if i < total then paintTile(cell,m.rows[i],i)
    end for
    m.top.FindNode("emptyTitle").visible = (total = 0)
    m.top.FindNode("emptyHelp").visible = (total = 0)
    if total = 0 then emptyMessage()
    if m.chosen=6 and m.pc.host=""
        m.top.FindNode("emptyTitle").visible=true
        m.top.FindNode("emptyHelp").visible=true
        m.top.FindNode("emptyTitle").text="Save broadcasts on your computer"
        m.top.FindNode("emptyHelp").text="Run Mahvareh Home on the same Wi-Fi, then select Pair computer."
    end if
    page = ""
    if total > 0 then page = "Page " + digits(Int(base/12)+1) + " of " + digits(Int((total-1)/12)+1)
    m.top.FindNode("pageInfo").text = page
    action="Menu"
    canStar=false
    if total>0
        current=m.rows[m.cursor]
        action="Watch live"
        canStar=not m.menu and current.personal<>true and current.mature<>true and current.branch=invalid
        if current.media="radio" then action="Listen"
        if current.media="film" or current.media="sound" then action="Play"
        if current.branch<>invalid then action="Select"
    else if m.chosen=9
        action="Search again"
    end if
    if m.menu then action="Select"
    m.top.FindNode("action").text=action
    for each key in ["starKey","starWord","starHint"]
        m.top.FindNode(key).visible = canStar
    end for
    if canStar
        isStarred = posInList(m.starred,m.rows[m.cursor])>=0
        if isStarred then m.top.FindNode("starHint").text = "Unfavorite" else m.top.FindNode("starHint").text = "Favorite"
    end if
    for each key in ["moreKey","moreWord","moreHint"]
        m.top.FindNode(key).visible = total>12 and not m.menu
    end for
    m.hint = "Left for menu"
    if m.menu then m.hint = "Back to return"
    if m.chosen=1 and m.sourceName<>"" and not m.menu then m.hint="Back to genres"
    if m.chosen=2 and m.sourceName<>"" and not m.menu then m.hint="Back to World TV"
    if m.chosen=4 or m.chosen=5 then m.hint="Archive + personal files"
    if m.chosen=6 and m.pc.host="" then m.hint="Run Mahvareh Home"
    if m.chosen=6 and m.pc.host<>"" then m.hint="Paired   /   "+m.pc.host
    if m.chosen=9 and not m.menu then m.hint="Back to clear search"
    if m.menu then m.hint="Back to return"
    clearStatus()
end sub

sub paintTile(cell as object, row as object, idx as integer)
    pic = "card"
    if idx=m.cursor and not m.menu then pic = "focused"
    cell.FindNode("surface").uri = "pkg:/images/"+pic+".png"
    tint = idx mod 12
    if row.shade <> invalid then tint = row.shade
    cell.FindNode("art").uri = "pkg:/images/mark"+digits(tint)+".png"
    cell.FindNode("mark").text = row.mark
    small = Len(row.name)>16
    cell.FindNode("title").visible = not small
    cell.FindNode("titleSmall").visible = small
    cell.FindNode("title").text = row.name
    cell.FindNode("titleSmall").text = row.name
    cell.FindNode("kind").text = row.genre
    starred = false
    if row.branch=invalid then starred = posInList(m.starred,row)>=0
    if row.mature=true and not m.adultOK
        cell.FindNode("title").text="Restricted"
        cell.FindNode("titleSmall").text="Restricted"
        cell.FindNode("mark").text="18+"
        cell.FindNode("kind").text="Confirm age"
    end if
    cell.FindNode("fav").visible = starred
end sub

sub emptyMessage()
    title = "No favorites yet"
    hint = "Highlight a channel and press the Star button to save it."
    if m.chosen = 8
        title = "No recent channels"
        hint = "Channels appear here after playback starts."
    else if m.chosen = 9
        title = "No channels found"
        hint = "Press OK to try another name, or Back to clear your search."
    else if m.waiting
        title = "Loading channels..."
        hint = "Press Back to choose another country or genre."
    else if m.chosen = 6
        title = "No channels available"
        hint = "Press OK to retry, or Back to pick a different list."
    end if
    m.top.FindNode("emptyTitle").text = title
    m.top.FindNode("emptyHelp").text = hint
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press then return false
    key = LCase(key)
    if m.keyboard <> invalid or m.confirm<>invalid then return false
    if m.playing then return playerKey(key)
    if m.menu
        if key = "up"
            m.nav = (m.nav+9) mod 10
        else if key = "down"
            m.nav = (m.nav+1) mod 10
        else if key = "back"
            m.menu = false
            m.nav = m.chosen
        else if key = "ok" or key = "right"
            if key = "right" and m.nav = m.chosen
                m.menu = false
            else
                selectSection(m.nav)
                return true
            end if
        else
            return false
        end if
        draw()
        return true
    end if
    total = m.rows.Count()
    if key = "back"
        if m.chosen = 9
            runSearch("")
        else if m.sourceName <> ""
            oldCursor = m.regionCursor
            selectSection(m.chosen)
            m.cursor = oldCursor
            draw()
        else if m.chosen <> 0
            selectSection(0)
        else
            m.top.exitRequested = true
        end if
        return true
    else if key = "left" and (m.cursor mod 3) = 0
        m.menu = true
        m.nav = m.chosen
    else if key = "replay"
        openSearch()
        return true
    else if key = "ok" or key = "play"
        if m.waiting then return true
        if total = 0
            if m.chosen = 9
                openSearch()
                return true
            end if
            m.menu=true
            m.nav=m.chosen
        else
            selected=m.rows[m.cursor]
            if selected.branch="genre" or selected.branch="world"
                openRegion(selected)
            else if selected.branch="pair"
                pairComputer()
            else if selected.branch="stop"
                sendHome({action:"stop"})
            else if selected.branch="refresh"
                queryShelf()
            else if selected.branch="disconnect"
                if m.homeJob<>invalid then return true
                m.pc={host:"",key:""}
                m.active=""
                m.library={movies:[],episodes:[],recordings:[]}
                persist()
                selectSection(6)
            else
                startChannel()
            end if
            return true
        end if
    else if key = "options" or key = "info"
        if total = 0 or inDirectory() then return true
        message = toggleFavorite(m.rows[m.cursor])
        if m.chosen = 7 then copySaved()
        draw()
        toast(message)
        return true
    else if key = "up" or key = "down" or key = "left" or key = "right" or key = "fastforward" or key = "rewind"
        m.cursor = moveCursor(m.cursor,total,key)
    else
        return false
    end if
    draw()
    return true
end function
