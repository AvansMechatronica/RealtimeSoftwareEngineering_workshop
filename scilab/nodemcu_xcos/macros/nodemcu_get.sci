// nodemcu_get.sci
//
// De huidige waarde van een live parameter (NODEMCU_PARAM) opvragen.
//
//   v = nodemcu_get("Kp")
//
// Revision: V0.1
// Modified: 11-12-2026

function v = nodemcu_get(name)
    resp = nodemcu_request("get " + name, ["#param " + name, "#error"]);
    l = resp($);
    if part(l, 1:6) == "#error" then
        error("nodemcu_get: " + part(l, 8:length(l)));
    end
    t = tokens(l, " ");
    v = strtod(t(3));
endfunction
