// nodemcu_load_params.sci
//
// Live parameters (NODEMCU_PARAM) uit een bestand van nodemcu_save_params naar
// het board sturen. Zonder bestandsnaam verschijnt een venster om het bestand
// te kiezen. In nodemcu_live zit dit onder de knop "Laden".
//
//   nodemcu_load_params("pid_goed.txt")
//   [fn, meldingen] = nodemcu_load_params()   // fn = "" bij annuleren
//
// Het hele bestand wordt eerst gecontroleerd; bij een fout verandert er niets.
// Het board begrenst elke waarde op [min, max]. Parameters die het model niet
// heeft, worden overgeslagen; parameters die niet in het bestand staan, houden
// hun waarde. Dat staat dan in "meldingen".
//
// Revision: V0.1
// Modified: 29-12-2026

function [fn, notes] = nodemcu_load_params(fn)
    notes = [];
    if ~exists("fn", "local") then
        fn = uigetfile("*.txt", pwd(), "Parameters laden");
    end
    if fn == "" | fn == [] then
        fn = "";
        return                  // geannuleerd
    end

    // ---- bestand lezen en controleren ---------------------------------------
    [fd, err] = mopen(fn, "rt");
    if err <> 0 then
        error("nodemcu_load_params: kan het bestand niet openen: " + fn);
    end
    txt = mgetl(fd);
    mclose(fd);
    fnames = []; fvals = [];
    for i = 1:size(txt, "*")
        l = stripblanks(txt(i), %t);
        if l == "" | part(l, 1) == "#" then
            continue
        end
        p = strindex(l, "=");
        ok = size(p, "*") == 1;
        if ok then
            name = stripblanks(part(l, 1:p - 1), %t);
            [v, rest] = strtod(stripblanks(part(l, p + 1:length(l)), %t));
            ok = name <> "" & rest == "" & ~isnan(v) & ~isinf(v);
        end
        if ~ok then
            error(msprintf("nodemcu_load_params: regel %d is geen ""naam = waarde"" (gebruik een decimale punt): %s", i, l));
        end
        if or(fnames == name) then
            error(msprintf("nodemcu_load_params: parameter %s staat meer dan één keer in het bestand.", name));
        end
        fnames = [fnames; name];
        fvals = [fvals; v];
    end
    if fnames == [] then
        error("nodemcu_load_params: geen parameters gevonden in " + fn);
    end

    // ---- naar het board -------------------------------------------------------
    names = nodemcu_params(%t);
    n = 0;
    for i = 1:size(fnames, "*")
        if ~or(names == fnames(i)) then
            notes = [notes; fnames(i) + ": niet in dit model, overgeslagen"];
            continue
        end
        v = nodemcu_set(fnames(i), fvals(i));
        n = n + 1;
        if abs(v - fvals(i)) > 1e-5 * max(1, abs(fvals(i))) then
            notes = [notes; msprintf("%s: %g begrensd op %g", fnames(i), fvals(i), v)];
        end
    end
    for i = 1:size(names, "*")
        if ~or(fnames == names(i)) then
            notes = [notes; names(i) + ": niet in het bestand, niet veranderd"];
        end
    end
    mprintf("%d parameters geladen uit %s\n", n, fn);
    for i = 1:size(notes, "*")
        mprintf("  %s\n", notes(i));
    end
endfunction
