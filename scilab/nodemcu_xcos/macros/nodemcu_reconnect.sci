// nodemcu_reconnect.sci
//
// Opnieuw verbinden nadat de verbinding is weggevallen, bijv. omdat het board
// is herstart. Het board heeft na een herstart enkele seconden nodig om weer
// op het WiFi-netwerk te komen; daarom wordt het een paar keer geprobeerd.
// Wordt gebruikt door nodemcu_request en nodemcu_live.
//
//   nodemcu_reconnect("192.168.1.23", 47270)
//
// Revision: V0.1
// Modified: 14-12-2026

function nodemcu_reconnect(host, port, maxwait)
    if ~exists("maxwait", "local") then
        maxwait = 20;       // [s]
    end
    nodemcu_disconnect();
    mprintf("Verbinding weg; opnieuw verbinden met %s ...\n", host);
    t0 = getdate("s");
    while %t
        try
            nodemcu_connect(host, port);
            return
        catch
            msg = lasterror();
        end
        // de bridge op deze pc is er meteen, of hij draait niet
        if host == "127.0.0.1" | getdate("s") - t0 > maxwait then
            error(msg);
        end
        sleep(500);
    end
endfunction
