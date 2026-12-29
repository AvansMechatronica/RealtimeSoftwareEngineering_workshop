// nodemcu_save_params.sci
//
// De huidige waarden van alle live parameters (NODEMCU_PARAM) op het board
// opslaan in een tekstbestand. Zonder bestandsnaam verschijnt een venster om
// het bestand te kiezen. In nodemcu_live zit dit onder de knop "Opslaan".
//
//   nodemcu_save_params("pid_goed.txt")
//   fn = nodemcu_save_params()          // fn = "" bij annuleren
//
// Het bestand heeft per parameter een regel "naam = waarde"; regels die met #
// beginnen zijn commentaar. Laden: nodemcu_load_params.
//
// Revision: V0.1
// Modified: 29-12-2026

function fn = nodemcu_save_params(fn)
    if ~exists("fn", "local") then
        fn = uiputfile("*.txt", pwd(), "Parameters opslaan");
    end
    if fn == "" | fn == [] then
        fn = "";
        return                  // geannuleerd
    end
    if fileext(fn) == "" then
        fn = fn + ".txt";
    end
    [names, vals] = nodemcu_params(%t);
    if names == [] then
        error("nodemcu_save_params: het model heeft geen live parameters (NODEMCU_PARAM-blokken).");
    end
    d = getdate();
    txt = [msprintf("# NodeMCU HIL parameters, %02d-%02d-%d %02d:%02d", d(6), d(2), d(1), d(7), d(8)); ..
           "# laden met de knop Laden in nodemcu_live, of met nodemcu_load_params"];
    for i = 1:size(names, "*")
        txt = [txt; msprintf("%s = %.9g", names(i), vals(i, 1))];
    end
    [fd, err] = mopen(fn, "wt");
    if err <> 0 then
        error("nodemcu_save_params: kan niet schrijven naar " + fn);
    end
    mputl(txt, fd);
    mclose(fd);
    mprintf("%d parameters opgeslagen in %s\n", size(names, "*"), fn);
endfunction
