// nodemcu_wifi.sci
//
// Kies hoe Scilab live met het board verbindt en schrijf de instellingen naar
// target/esp32/include/wifi_config.h. Daarna opnieuw bouwen en flashen.
//
//   nodemcu_wifi("usb")                              // alleen USB (bridge), standaard
//   nodemcu_wifi("netwerk", "MijnWiFi", "wachtwoord") // ESP32 in je WiFi-netwerk
//   nodemcu_wifi("hotspot")                          // ESP32 maakt eigen WiFi
//   nodemcu_wifi("hotspot", "HIL-groep3", "geheim123") // eigen naam/wachtwoord
//
// Staat er een NODEMCU_COMM-blok in je diagram, dan schrijft
// nodemcu_prepare_target() deze instellingen uit dat blok; de keuze hier
// wordt dan overschreven.
//
// Hotspot: verbind je pc met het WiFi-netwerk van de ESP32 en gebruik
// nodemcu_connect("192.168.4.1"). Netwerk: het IP-adres staat op het
// OLED-display en in de seriële monitor; nodemcu_connect("<ip>").
// USB werkt altijd daarnaast (bridge), ook als WiFi aan staat.
//
// wifi_config.h staat in .gitignore: je wachtwoord komt niet in git.
//
// Revision: V0.1
// Modified: 13-12-2026

function nodemcu_wifi(mode, ssid, pass, port)
    if ~exists("mode", "local") then
        mode = "usb";
    end
    if ~exists("port", "local") then
        port = 47270;
    end
    mode = convstr(mode, "l");
    select mode
    case "usb" then
        m = 0; ssid = ""; pass = "";
    case "netwerk" then
        m = 1;
        if ~exists("ssid", "local") | ~exists("pass", "local") then
            error("nodemcu_wifi: gebruik nodemcu_wifi(""netwerk"", ""<naam>"", ""<wachtwoord>"")");
        end
    case "station" then
        m = 1;
        if ~exists("ssid", "local") | ~exists("pass", "local") then
            error("nodemcu_wifi: gebruik nodemcu_wifi(""netwerk"", ""<naam>"", ""<wachtwoord>"")");
        end
    case "hotspot" then
        m = 2;
        if ~exists("ssid", "local") then
            ssid = "NodeMCU-HIL";
        end
        if ~exists("pass", "local") then
            pass = "nodemcuhil";
        end
        if length(pass) < 8 then
            error("nodemcu_wifi: het wachtwoord van de hotspot moet minstens 8 tekens hebben.");
        end
    else
        error("nodemcu_wifi: kies ""usb"", ""netwerk"" of ""hotspot"".");
    end
    if m == 1 & strindex(convstr(ssid, "l"), "eduroam") <> [] then
        error(["nodemcu_wifi: eduroam werkt niet. Het gebruikt een persoonlijke login"
               "(WPA2-Enterprise) en laat geen verkeer tussen apparaten toe."
               "Gebruik nodemcu_wifi(""hotspot""), of een eigen router of de hotspot van je telefoon."]);
    end
    if or(strindex(ssid + pass, ["""", "\"]) <> []) then
        error("nodemcu_wifi: gebruik geen aanhalingstekens of backslashes in naam of wachtwoord.");
    end

    [m_, p_] = libraryinfo("nodemcu_xcoslib");
    root = fullpath(fullfile(p_, ".."));
    f = fullfile(root, "target", "esp32", "include", "wifi_config.h");
    lines = [
        "// wifi_config.h - gemaakt door nodemcu_wifi() in Scilab"
        "// Niet in git (staat in .gitignore)."
        ""
        msprintf("#define HIL_LINK_WIFI   %d   // 0 = alleen USB, 1 = WiFi-netwerk, 2 = hotspot", m)
        msprintf("#define HIL_TCP_PORT    %d", port)
    ];
    if m == 1 then
        lines = [lines
                 msprintf("#define HIL_WIFI_SSID   ""%s""", ssid)
                 msprintf("#define HIL_WIFI_PASS   ""%s""", pass)];
    elseif m == 2 then
        lines = [lines
                 msprintf("#define HIL_AP_SSID     ""%s""", ssid)
                 msprintf("#define HIL_AP_PASS     ""%s""", pass)];
    end
    mputl(lines, f);
    select m
    case 0 then
        mprintf("Live verbinding: alleen USB (bridge). Opnieuw bouwen en flashen.\n");
    case 1 then
        mprintf("Live verbinding: WiFi-netwerk ""%s"". Opnieuw bouwen en flashen;\n", ssid);
        mprintf("het IP-adres staat daarna op het OLED-display: nodemcu_connect(""<ip>"").\n");
    case 2 then
        mprintf("Live verbinding: hotspot ""%s"" (wachtwoord ""%s""). Opnieuw bouwen en flashen,\n", ssid, pass);
        mprintf("verbind je pc met dit WiFi-netwerk en gebruik nodemcu_connect(""192.168.4.1"").\n");
    end
endfunction
