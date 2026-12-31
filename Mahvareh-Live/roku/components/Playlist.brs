' Read broadcast playlist metadata only. No JavaScript, redirects to custom
' players, arbitrary headers, or VLC/Kodi-specific playback options.
function newReader() as object
    return {
        address: CreateObject("roRegex", "^https://([a-z0-9_-]+[.])+[a-z]{2,24}(:[0-9]{2,5})?/[^?# |]*[.]m3u8([?][^ |]*)?$", "i")
        blocked: CreateObject("roRegex", "(localhost|[.]local[:/]|[.]internal[:/]|[.]lan[:/]|onetv[.]app|[.]workers[.]dev|[?&](auth|token|signature|key|session|password)=)", "i")
        suffix: CreateObject("roRegex", " +(tvg-[a-z]+|group-title|catchup[-a-z]*)=.*$", "i")
        tags: CreateObject("roRegex", " +(\(|\[).*$", "")
        category: CreateObject("roRegex", "group-title=" + Chr(34) + "([^" + Chr(34) + ";]*)", "i")
        skip: CreateObject("roRegex", "adult|xxx|porn|18[+]|radio|nsfw|erotic|miami tv", "i")
        rows: [], seen:{}, names:{}, updates:{}
    }
end function

function streamOkay(p as object, url as string) as boolean
    if Len(url) > 900 then return false
    if not p.address.IsMatch(url) then return false
    return not p.blocked.IsMatch(url)
end function

sub ingest(p as object, body as string, labels as dynamic)
    meta = ""
    for each raw in body.Split(Chr(10))
        line = raw.Trim()
        if Left(line,8) = "#EXTINF:"
            meta = line
        else if line <> "" and Left(line,1) <> "#" and meta <> ""
            info = meta
            meta = ""
            if streamOkay(p,line) and not p.seen.DoesExist(line)
                comma = Instr(1,info,",")
                if comma > 0
                    title = p.suffix.Replace(Mid(info,comma+1),"").Trim()
                    title = p.tags.Replace(title,"").Trim()
                    if title <> "" and not p.skip.IsMatch(info)
                        if labels <> invalid
                            canonical = labels[LCase(title)]
                            if canonical <> invalid
                                if not p.updates.DoesExist(canonical) then p.updates[canonical] = []
                                p.updates[canonical].Push(line)
                                p.seen[line] = true
                            end if
                        else
                            kind = "Live TV"
                            tags = p.category.Match(info)
                            if tags.Count() > 1
                                if tags[1] <> "" and tags[1] <> "Undefined" then kind = Left(tags[1],30)
                            end if
                            title = Left(title,75)
                            if not p.names.DoesExist(title)
                                item = {name:title, genre:kind, mark:UCase(Left(title,2)), urls:[line]}
                                p.rows.Push(item)
                                p.names[title] = item
                            else
                                existing = p.names[title]
                                if existing.urls.Count() < 6 then existing.urls.Push(line)
                            end if
                            p.seen[line] = true
                            if p.rows.Count() >= 2600 then return
                        end if
                    end if
                end if
            end if
        else if Left(line,11) = "#EXTVLCOPT:" or Left(line,10) = "#KODIPROP:"
            meta = ""
        end if
    end for
end sub
