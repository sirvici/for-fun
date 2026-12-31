sub Main()
    screen = CreateObject("roSGScreen")
    queue = CreateObject("roMessagePort")
    screen.SetMessagePort(queue)
    scene = screen.CreateScene("ChannelScene")
    if scene = invalid then return
    scene.ObserveField("exitRequested", queue)
    section = CreateObject("roRegistrySection", "MahvarehLive1")
    scene.ObserveField("savePrefs", queue)
    if section <> invalid
        if section.Exists("prefs") then scene.initialPrefs = section.Read("prefs")
    end if
    monitor = CreateObject("roAppMemoryMonitor")
    usingAppEvents = false
    if monitor <> invalid
        monitor.SetMessagePort(queue)
        usingAppEvents = monitor.EnableMemoryWarningEvent(true)
    end if
    if usingAppEvents
        if memoryIsTight(monitor, invalid) then scene.compactArtwork = true
    else
        ' Older players can still report device-wide low memory.
        device = CreateObject("roDeviceInfo")
        if device <> invalid
            device.SetMessagePort(queue)
            device.EnableLowGeneralMemoryEvent(true)
        end if
    end if
    screen.Show()
    while true
        event = Wait(0, queue)
        if type(event) = "roSGScreenEvent"
            if event.IsScreenClosed() then return
        else if type(event) = "roSGNodeEvent"
            if LCase(event.GetField()) = "exitrequested" then return
            if LCase(event.GetField()) = "saveprefs"
                saved = false
                if section <> invalid
                    if section.Write("prefs", event.GetData()) then saved = section.Flush()
                end if
                if not saved then scene.saveFailed = true
            end if
        else if type(event) = "roAppMemoryNotificationEvent"
            if usingAppEvents
                if memoryIsTight(monitor, event.GetInfo()) then scene.compactArtwork = true
            end if
        else if type(event) = "roDeviceInfoEvent"
            if deviceMemoryIsLow(event.GetInfo()) then scene.compactArtwork = true
        end if
    end while
end sub
