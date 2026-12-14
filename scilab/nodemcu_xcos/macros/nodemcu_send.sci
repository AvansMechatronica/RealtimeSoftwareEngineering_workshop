// nodemcu_send.sci
//
// Eén regel (commando) naar het board sturen, bijv. nodemcu_send("s").
//
// Revision: V0.1
// Modified: 11-12-2026

function nodemcu_send(line)
    global NODEMCU_CONN
    if typeof(NODEMCU_CONN) <> "st" then
        nodemcu_connect();
    end
    wr = NODEMCU_CONN.wr;
    wr.println(line);
    if wr.checkError() then
        nodemcu_disconnect();
        error("nodemcu_send: de verbinding met het board is verbroken. Maak opnieuw verbinding met nodemcu_connect.");
    end
endfunction
