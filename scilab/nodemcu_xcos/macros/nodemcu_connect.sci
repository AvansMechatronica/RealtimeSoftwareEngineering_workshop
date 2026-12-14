// nodemcu_connect.sci
//
// Verbinding met het board:
//   - via USB: tools/nodemcu_bridge.py zet de COM-poort door naar TCP op deze pc
//   - via WiFi: direct met de ESP32 (netwerk of hotspot, zie nodemcu_wifi)
//
//   nodemcu_connect()                     // bridge op deze pc, poort 47270
//   nodemcu_connect(47271)                // bridge op een andere poort
//   nodemcu_connect("192.168.4.1")        // ESP32-hotspot
//   nodemcu_connect("192.168.1.23")       // ESP32 in je WiFi-netwerk (IP op OLED)
//   nodemcu_connect("nodemcu-hil.local")  // idem, via mDNS (als je pc dat kent)
//
// Daarna: nodemcu_params(), nodemcu_set("Kp", 0.5), nodemcu_live()
//
// Revision: V0.1
// Modified: 11-12-2026

function nodemcu_connect(host, port)
    if ~exists("host", "local") then
        host = "127.0.0.1";
    end
    if type(host) <> 10 then        // alleen een poortnummer opgegeven
        port = host;
        host = "127.0.0.1";
    end
    if ~exists("port", "local") then
        port = 47270;
    end
    global NODEMCU_CONN
    if typeof(NODEMCU_CONN) == "st" then
        nodemcu_disconnect();
    end
    jimport java.net.Socket;
    jimport java.net.InetSocketAddress;
    jimport java.io.BufferedReader;
    jimport java.io.InputStreamReader;
    jimport java.io.PrintWriter;
    try
        // verbinden met een time-out van 3 s (anders wacht Java soms minuten)
        s = Socket.new();
        s.connect(InetSocketAddress.new(host, int32(port)), int32(3000));
    catch
        if host == "127.0.0.1" then
            error(msprintf("nodemcu_connect: geen verbinding op poort %d. Start eerst tools/nodemcu_bridge.py (zie de documentatie).", port));
        else
            error(msprintf("nodemcu_connect: geen verbinding met %s:%d. Zit je pc in hetzelfde WiFi-netwerk (of op de hotspot van de ESP32) en klopt het IP-adres op het OLED-display?", host, port));
        end
    end
    s.setTcpNoDelay(%t);
    rd = BufferedReader.new(InputStreamReader.new(s.getInputStream()));
    wr = PrintWriter.new(s.getOutputStream(), %t);
    NODEMCU_CONN = struct("sock", s, "rd", rd, "wr", wr, "host", host, "port", port);
    if host == "127.0.0.1" then
        mprintf("Verbonden met de bridge op poort %d.\n", port);
    else
        mprintf("Verbonden met de ESP32 op %s:%d.\n", host, port);
    end
endfunction
