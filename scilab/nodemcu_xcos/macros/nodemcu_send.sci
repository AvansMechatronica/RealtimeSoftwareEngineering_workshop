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
    NODEMCU_CONN.wr.println(line);
endfunction
