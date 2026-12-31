function digits(i as integer) as string
    return StrI(i).Trim()
end function

function pageBase(cursor as integer) as integer
    return cursor - (cursor mod 12)
end function

function moveCursor(cursor as integer, n as integer, key as string) as integer
    if n = 0 then return 0
    if key = "left" and (cursor mod 3) > 0 then return cursor - 1
    if key = "right" and cursor + 1 < n then return cursor + 1
    if key = "up"
        if cursor >= 3 then return cursor-3
        return n - 1 - ((n + 2 - cursor) mod 3)
    end if
    if key = "down"
        if cursor+3 < n then return cursor+3
        if cursor - (cursor mod 3) + 3 < n then return n-1
        return cursor mod 3
    end if
    if key = "fastforward"
        if pageBase(cursor)+12 >= n then return 0
        return pageBase(cursor)+12
    end if
    if key = "rewind"
        if cursor < 12 then return pageBase(n-1)
        return pageBase(cursor)-12
    end if
    return cursor
end function

function getChannels(items as object, genre as string, query as string) as object
    found = []
    term = LCase(query.Trim())
    for each item in items
        if genre = "" or item.genre = genre
            if term = "" or Instr(1,LCase(item.name+" "+item.genre),term) > 0 then found.Push(item)
        end if
    end for
    return found
end function

function indexByName(rows as object) as object
    index = {}
    for each row in rows
        index[row.name] = row
    end for
    return index
end function

function sameChannel(a as object,b as object) as boolean
    if a.name <> b.name then return false
    if a.home = true and b.home = true then return true
    if a.urls=invalid or b.urls=invalid then return false
    return a.urls[0] = b.urls[0]
end function

function posInList(rows as object, item as object) as integer
    for i=0 to rows.Count()-1
        if sameChannel(rows[i],item) then return i
    end for
    return -1
end function

function snapshot(rows as object) as object
    values = []
    for each item in rows
        if item.memo<>invalid
            values.Push(item.memo)
        else if item.home = true
            values.push(item.name)
        else
            values.push({name:item.name, genre:item.genre, mark:item.mark, url:item.urls[0]})
        end if
    end for
    return values
end function

function restoreList(saved as dynamic, index as object) as object
    result = []
    if type(saved) <> "roArray" then return result
    for each value in saved
        if type(value) = "roAssociativeArray"
            if value.url <> invalid and value.name <> invalid and value.genre <> invalid and value.mark <> invalid
                if Left(value.url,8) = "https://" or Left(value.url,7) = "http://" then result.Push({name:value.name, genre:value.genre, mark:value.mark, urls:[value.url]})
            end if
        else if type(value) = "String" or type(value) = "roString"
            if index.DoesExist(value) then result.Push(index[value])
        end if
    end for
    return result
end function

function urlsFor(item as object, updates as object) as object
    urls = []
    seen = {}
    ' Retain the checked first choice, then try refreshed alternatives.
    urls.Push(item.urls[0])
    seen[item.urls[0]] = true
    choices = []
    if item.home = true
        if updates.DoesExist(item.name) then choices.Push(updates[item.name])
    end if
    choices.Push(item.urls)
    for each list in choices
        for each url in list
            if not seen.DoesExist(url)
                seen[url] = true
                urls.push(url)
            end if
        end for
    end for
    return urls
end function
