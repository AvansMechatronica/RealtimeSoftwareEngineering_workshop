// nodemcu_set.sci
//
// Een live parameter (NODEMCU_PARAM) van het draaiende model veranderen.
// Het board begrenst de waarde op [min, max]; de toegepaste waarde komt terug.
//
//   nodemcu_set("Kp", 0.5)
//
// Revision: V0.1
// Modified: 11-12-2026

function v = nodemcu_set(name, value)
    resp = nodemcu_request(msprintf("set %s %.9g", name, value), ["#param " + name, "#error"]);
    l = resp($);
    if part(l, 1:6) == "#error" then
        error("nodemcu_set: " + part(l, 8:length(l)));
    end
    t = tokens(l, " ");
    v = strtod(t(3));
    if abs(v - value) > 1e-6 * max(1, abs(value)) then
        mprintf("%s begrensd op %g (bereik %s .. %s)\n", name, v, t(4), t(5));
    end
endfunction
