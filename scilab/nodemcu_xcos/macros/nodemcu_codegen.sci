// nodemcu_codegen.sci
//
// Code genereren en het target klaarzetten in één stap, zonder de
// codegeneratie-dialoog van Xcos.
//
// Gebruik:
//   importXcosDiagram("mijn_regeling.zcos");     // geeft scs_m
//   nodemcu_codegen(scs_m, "<repo>/scilab/codegen/HIL", "HIL")
//   nodemcu_codegen(scs_m, "../codegen/HIL", "HIL")   // relatief t.o.v. pwd(),
//                                                     // vanuit scilab/nodemcu_xcos
//   nodemcu_codegen(scs_m, "<repo>/scilab/codegen/HIL", "HIL", 50)   // stream 50 Hz
//
// Wat het doet:
//   1. evalueert de parameters met de context van het diagram;
//   2. genereert C-code van de (enige) superblock op het hoogste niveau in
//      codegen_dir met naam model_name (zoals rechtsklik > Code generation);
//   3. roept nodemcu_prepare_target() aan met dezelfde map en naam.
// Daarna: pio run -t upload in target/esp32.
//
// Het diagram in Xcos (en het .zcos-bestand) blijft ongewijzigd.
//
// Revision: V0.1
// Modified: 11-12-2026

function nodemcu_codegen(scs_m, codegen_dir, model_name, stream_hz)
    if ~exists("stream_hz", "local") then
        stream_hz = 100;
    end
    if strindex(model_name, [" ", "-"]) <> [] then
        error("nodemcu_codegen: gebruik in de naam alleen letters, cijfers en _.");
    end

    // ---- superblock zoeken -------------------------------------------------
    ksb = 0;
    for i = 1:size(scs_m.objs)
        o = scs_m.objs(i);
        if typeof(o) == "Block" then
            if typeof(o.model.sim) == "string" then
                if o.model.sim == "super" then
                    if ksb <> 0 then
                        error("nodemcu_codegen: meer dan één superblock op het hoogste niveau.");
                    end
                    ksb = i;
                end
            end
        end
    end
    if ksb == 0 then
        error("nodemcu_codegen: geen superblock gevonden op het hoogste niveau.");
    end

    // ---- parameters evalueren met de context -------------------------------
    %scicos_context = struct();
    [%scicos_context, ierr] = script2var(scs_m.props.context, %scicos_context);
    if ierr <> 0 then
        error("nodemcu_codegen: fout in de context van het diagram.");
    end
    %cpr = list();
    needcompile = 4;
    [scs_m, %cpr, needcompile, ok] = do_eval(scs_m, %cpr, %scicos_context);
    if ~ok then
        error("nodemcu_codegen: de parameters konden niet worden geëvalueerd.");
    end

    // ---- code genereren ----------------------------------------------------
    if ~isdir(codegen_dir) then
        mkdir(codegen_dir);
    end
    // relatief pad (bijv. "../codegen/HIL" vanuit scilab/nodemcu_xcos) omzetten
    // naar een volledig pad, zodat de codegeneratie niet afhangt van de werkmap
    codegen_dir = fullpath(codegen_dir);
    // Antwoorden voor de dialoog van de codegeneratie (naam, map, extra libs).
    // Scilab zoekt functies dynamisch op, dus deze lokale versie wordt
    // gebruikt door de aangeroepen codegeneratie.
    function str = x_mdialog(desc, labels, ini)
        str = [model_name; codegen_dir; ""];
    endfunction
    %scicos_prob = %f;
    %scicos_debug_gr = %f;
    [ok, XX] = do_compile_superblock42(scs_m.objs(ksb), [], [], %f);
    if ~ok then
        error("nodemcu_codegen: de codegeneratie is mislukt (zie de meldingen hierboven).");
    end
    mprintf("Code gegenereerd in %s\n", codegen_dir);

    // ---- target klaarzetten ------------------------------------------------
    nodemcu_prepare_target(scs_m, codegen_dir, model_name, stream_hz);
endfunction
