// NODEMCU_COMM.sci
//
// Xcos interface function: instellingen voor de live verbinding met Scilab.
// Een configuratieblok zonder poorten; zet het op het hoogste niveau van het
// diagram (naast NODEMCU_CLK). Het rekent niets: nodemcu_prepare_target()
// (en nodemcu_codegen) leest de instellingen en schrijft
// target/esp32/include/wifi_config.h.
//
//   Verbinding 0 = USB (tools/nodemcu_bridge.py)
//              1 = WiFi-netwerk (de ESP32 verbindt met netwerknaam/wachtwoord)
//              2 = hotspot op de ESP32 (netwerknaam/wachtwoord van de hotspot)
//
// Let op: het wachtwoord komt in het .zcos-bestand te staan. Zet een diagram
// met een echt WiFi-wachtwoord niet in een openbare repository.
//
// Zonder dit blok blijft de keuze van nodemcu_wifi() gelden.
//
// Revision: V0.1
// Modified: 13-12-2026

function [x, y, typ] = NODEMCU_COMM(job, arg1, arg2)
    x = []; y = []; typ = [];
    select job
    case "set" then
        x = arg1;
        graphics = arg1.graphics;
        exprs    = graphics.exprs;
        model    = arg1.model;
        while %t do
            [ok, mode, ssid, pass, port, hz, exprs] = scicos_getvalue( ..
                ["NodeMCU live verbinding met Scilab"; ..
                 "0 = USB (bridge), 1 = WiFi-netwerk, 2 = hotspot op de ESP32"; ..
                 "Netwerknaam/wachtwoord: van je netwerk (1) of van de hotspot (2)"; ..
                 "Let op: eduroam werkt niet met 1 (gebruik 2, hotspot)"], ..
                ["Verbinding (0 = USB, 1 = WiFi-netwerk, 2 = hotspot)"; ..
                 "Netwerknaam (SSID)"; "Wachtwoord"; ..
                 "TCP-poort"; "Streamfrequentie scope-signalen [Hz]"], ..
                list("vec", 1, "str", 1, "str", 1, "vec", 1, "vec", 1), exprs);
            if ~ok then
                break
            end
            if and(mode <> [0 1 2]) then
                block_parameter_error(msprintf("Verbinding: %d", mode), ..
                    "Kies 0 (USB), 1 (WiFi-netwerk) of 2 (hotspot).");
                ok = %f;
            elseif mode == 1 & stripblanks(ssid) == "" then
                block_parameter_error("Netwerknaam is leeg", ..
                    "Vul de naam van je WiFi-netwerk in.");
                ok = %f;
            elseif mode == 1 & strindex(convstr(ssid, "l"), "eduroam") <> [] then
                block_parameter_error("eduroam werkt niet", ..
                    ["eduroam gebruikt een persoonlijke login (WPA2-Enterprise) en laat geen"; ..
                     "verkeer tussen apparaten toe. Kies 2 (hotspot op de ESP32), of 1 met"; ..
                     "een eigen router of de hotspot van je telefoon."]);
                ok = %f;
            elseif mode == 2 & length(pass) < 8 then
                block_parameter_error("Wachtwoord te kort", ..
                    "Het wachtwoord van de hotspot moet minstens 8 tekens hebben.");
                ok = %f;
            elseif or(strindex(ssid + pass, ["""", "\"]) <> []) then
                block_parameter_error("Ongeldig teken", ..
                    "Gebruik geen aanhalingstekens of backslashes.");
                ok = %f;
            elseif port < 1 | port > 65535 | hz <= 0 then
                block_parameter_error(msprintf("Poort %d, streamfrequentie %g", port, hz), ..
                    "Poort 1..65535, streamfrequentie groter dan 0.");
                ok = %f;
            end
            if ok then
                model.opar = list([round(mode); round(port); hz]);
                graphics.exprs = exprs;
                x.graphics = graphics;
                x.model = model;
                break
            end
        end

    case "define" then
        mode = 0; ssid = "NodeMCU-HIL"; pass = "nodemcuhil"; port = 47270; hz = 100;

        model = scicos_model();
        model.sim       = list("nodemcu_comm", 4);   // doet niets
        model.opar      = list([mode; port; hz]);
        model.in        = [];
        model.out       = [];
        model.evtin     = [];
        model.evtout    = [];
        model.blocktype = "c";
        model.dep_ut    = [%f %f];

        exprs = [string(mode); ssid; pass; string(port); string(hz)];
        gr_i = [];
        x = standard_define([3 2], model, exprs, gr_i);
        x.graphics.style = "blockWithLabel;displayedLabel=VERBINDING<BR>%1$s";
    end
endfunction
