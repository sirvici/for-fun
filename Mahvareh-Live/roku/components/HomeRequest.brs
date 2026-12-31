sub init()
    m.top.functionName = "sendRequest"
end sub

sub sendRequest()
    port = CreateObject("roMessagePort")
    request = CreateObject("roUrlTransfer")
    request.SetMessagePort(port)
    request.SetUrl("http://"+m.top.hostIP+":9734/remote")
    request.AddHeader("Content-Type","application/json")
    if request.AsyncPostFromString(FormatJson(m.top.payload))
        reply = Wait(11500,port)
        if type(reply) = "roUrlEvent"
            if reply.GetResponseCode() = 200
                raw = reply.GetString()
                if Len(raw)<2000000
                    data = ParseJson(raw)
                    if type(data)="roAssociativeArray"
                        if data.ok <> invalid and data.message <> invalid and data.active <> invalid
                            m.top.result = data
                            return
                        end if
                    end if
                end if
            end if
        else
            request.AsyncCancel()
        end if
    end if
    m.top.result = {ok:false, message:"Computer offline", active:""}
end sub
