// nodemcu_request.sci
//
// Commando sturen en wachten op het antwoord (#param/#end/#error);
// scope-data die intussen binnenkomt wordt overgeslagen. Is de verbinding
// weg (board herstart), dan wordt één keer opnieuw verbonden.
//
// Revision: V0.2
// Modified: 14-12-2026

function resp = nodemcu_request(cmd, until, timeout)
    if ~exists("timeout", "local") then
        timeout = 2;
    end
    global NODEMCU_CONN
    if typeof(NODEMCU_CONN) <> "st" then
        nodemcu_connect();
    end
    host = NODEMCU_CONN.host;
    port = NODEMCU_CONN.port;
    for attempt = 1:2
        resp = [];
        msg = "";
        done = %f;
        try
            nodemcu_send(cmd);
            tm = nm_seconds();
            while nm_seconds() - tm < timeout
                ls = nodemcu_readlines(500);
                for i = 1:size(ls, "*")
                    l = ls(i);
                    if part(l, 1) == "#" then
                        resp = [resp; l];
                        for u = until
                            if part(l, 1:length(u)) == u then
                                done = %t;
                            end
                        end
                        if done then
                            break
                        end
                    end
                end
                if done then
                    break
                end
                sleep(10);
            end
        catch
            msg = lasterror();
        end
        if done then
            return
        end
        if attempt == 1 then
            nodemcu_reconnect(host, port);
        end
    end
    if msg <> "" then
        error(msg);
    end
    error(msprintf("nodemcu_request: geen antwoord op ""%s"" binnen %g s. Draait het model en de bridge?", cmd, timeout));
endfunction

// seconden sinds 1-1-1970 met ms; los van tic/toc, want die gebruikt
// nodemcu_live zelf
function t = nm_seconds()
    d = getdate();
    t = getdate("s") + d(10) / 1000;
endfunction
