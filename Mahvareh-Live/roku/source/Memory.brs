function memoryIsTight(monitor as object, info as dynamic) as boolean
    used = monitor.GetMemoryLimitPercent()
    available = monitor.GetChannelAvailableMemory()
    limits = monitor.GetChannelMemoryLimit()
    if info <> invalid
        if info.memoryUsagePercent <> invalid then used = info.memoryUsagePercent
    end if
    ' Switch to the lighter guide at 80 percent usage or below 4 MiB of headroom.
    tight = used >= 80 or (available >= 0 and available < 4096)
    if tight and limits <> invalid
        print "Mahvareh memory pressure, percent used "; used; ", free KiB "; available; ", foreground limit "; limits.maxForegroundMemory
    end if
    return tight
end function

function deviceMemoryIsLow(info as dynamic) as boolean
    if info = invalid then return false
    if info.generalMemoryLevel = invalid then return false
    return info.generalMemoryLevel = "low" or info.generalMemoryLevel = "critical"
end function
