// nodemcu_readlines.sci
//
// Beschikbare regels van de bridge lezen (niet blokkerend).
//
// Revision: V0.1
// Modified: 11-12-2026

function lines = nodemcu_readlines(maxn)
    global NODEMCU_CONN
    if ~exists("maxn", "local") then
        maxn = 1000;
    end
    lines = [];
    if typeof(NODEMCU_CONN) <> "st" then
        error("nodemcu_readlines: geen verbinding. Maak eerst verbinding met nodemcu_connect.");
    end
    rd = NODEMCU_CONN.rd;
    n = 0;
    while n < maxn
        // Als het board herstart (flashen, reset, openen van de seriële monitor)
        // geeft Java hier een SocketException ("Connection reset").
        lost = %f;
        try
            klaar = rd.ready();
            if klaar then
                l = rd.readLine();
            end
        catch
            lost = %t;
        end
        if lost then
            nodemcu_disconnect();
            error("nodemcu_readlines: de verbinding met het board is verbroken (board herstart of WiFi weg). Maak opnieuw verbinding met nodemcu_connect.");
        end
        if ~klaar then
            break
        end
        if typeof(l) <> "string" then
            break
        end
        lines = [lines; l];
        n = n + 1;
    end
endfunction
