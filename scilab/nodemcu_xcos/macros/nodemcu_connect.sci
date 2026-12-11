// nodemcu_connect.sci
//
// Verbinding met het board via tools/nodemcu_bridge.py (TCP op deze pc).
// Scilab heeft geen seriële poort; de bridge zet de COM-poort door naar TCP.
//
//   nodemcu_connect()            // standaardpoort 47270
//   nodemcu_connect(47271)
//
// Daarna: nodemcu_params(), nodemcu_set("Kp", 0.5), nodemcu_live()
//
// Revision: V0.1
// Modified: 11-12-2026

function nodemcu_connect(port)
    if ~exists("port", "local") then
        port = 47270;
    end
    global NODEMCU_CONN
    if typeof(NODEMCU_CONN) == "st" then
        nodemcu_disconnect();
    end
    jimport java.net.Socket;
    jimport java.io.BufferedReader;
    jimport java.io.InputStreamReader;
    jimport java.io.PrintWriter;
    try
        s = Socket.new("127.0.0.1", int32(port));
    catch
        error(msprintf("nodemcu_connect: geen verbinding op poort %d. Start eerst tools/nodemcu_bridge.py (zie de documentatie).", port));
    end
    s.setTcpNoDelay(%t);
    rd = BufferedReader.new(InputStreamReader.new(s.getInputStream()));
    wr = PrintWriter.new(s.getOutputStream(), %t);
    NODEMCU_CONN = struct("sock", s, "rd", rd, "wr", wr);
    mprintf("Verbonden met de bridge op poort %d.\n", port);
endfunction
