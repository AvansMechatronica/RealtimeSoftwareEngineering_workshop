// nodemcu_disconnect.sci
//
// Verbinding met de bridge sluiten.
//
// Revision: V0.1
// Modified: 11-12-2026

function nodemcu_disconnect()
    global NODEMCU_CONN
    if typeof(NODEMCU_CONN) == "st" then
        try
            NODEMCU_CONN.sock.close();
        catch
        end
    end
    NODEMCU_CONN = [];
endfunction
