// nodemcu_params.sci
//
// Live parameters (NODEMCU_PARAM-blokken) van het draaiende model opvragen.
//
//   nodemcu_params()                // toont de lijst
//   [namen, w] = nodemcu_params()   // w = [waarde, min, max] per parameter
//
// Vereist een draaiende tools/nodemcu_bridge.py (zie nodemcu_connect).
//
// Revision: V0.1
// Modified: 11-12-2026

function [names, vals] = nodemcu_params(quiet)
    if ~exists("quiet", "local") then
        quiet = %f;
    end
    resp = nodemcu_request("list", ["#end", "#error"]);
    names = [];
    vals = [];
    for i = 1:size(resp, "*")
        t = tokens(resp(i), " ");
        if t(1) == "#param" & size(t, "*") >= 5 then
            names = [names; t(2)];
            vals = [vals; strtod(t(3:5))'];
        end
    end
    if ~quiet then
        if names == [] then
            mprintf("  (geen parameters; gebruik NODEMCU_PARAM-blokken in je model)\n");
        end
        for i = 1:size(names, "*")
            mprintf("  %-15s %10.4g   [%g .. %g]\n", names(i), vals(i, 1), vals(i, 2), vals(i, 3));
        end
    end
endfunction
