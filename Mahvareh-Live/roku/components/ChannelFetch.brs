sub init()
    m.top.functionName = "runFetch"
end sub

function downloadPlaylist(url as string) as string
    request = CreateObject("roUrlTransfer")
    inbox = CreateObject("roMessagePort")
    request.SetMessagePort(inbox)
    request.SetCertificatesFile("common:/certs/ca-bundle.crt")
    request.EnableEncodings(true)
    request.SetUrl(url)
    if request.AsyncGetToString()
        response = Wait(9000,inbox)
        if type(response) = "roUrlEvent"
            if response.GetResponseCode() = 200
                body = response.GetString()
                if Len(body) < 2400000 then return body
            end if
        else
            request.AsyncCancel()
        end if
    end if
    return ""
end function

sub runFetch()
    feeds = m.top.regionalFeeds
    home = true
    if feeds <> invalid then home = (feeds.Count() = 0)
    if home
        sources = ParseJson(ReadAsciiFile("pkg:/sources.json"))
        feeds = sources.feeds
    end if
    reader = newReader()
    successes = 0
    for i = 0 to feeds.Count()-1
        body = downloadPlaylist(feeds[i])
        if Instr(1,Left(body,24),"#EXTM3U") > 0
            aliases = invalid
            if home then aliases = sources.labels[i]
            ingest(reader,body,aliases)
            successes = successes + 1
        end if
    end for
    m.top.result = {ok:(successes > 0), rows:reader.rows, updates:reader.updates}
end sub
