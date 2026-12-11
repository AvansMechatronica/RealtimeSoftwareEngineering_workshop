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
    rd = NODEMCU_CONN.rd;
    n = 0;
    while n < maxn
        if ~rd.ready() then
            break
        end
        l = rd.readLine();
        if typeof(l) <> "string" then
            break
        end
        lines = [lines; l];
        n = n + 1;
    end
endfunction
