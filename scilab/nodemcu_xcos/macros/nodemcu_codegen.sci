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
// Windows: de gegenereerde DLL wordt gelinkt tegen de import-bibliotheek van de
// toolbox (src/c/libnodemcu_xcos.a of .lib). Bouw de toolbox dus met dezelfde
// compiler (nodemcu_builder.sce) als waarmee je code genereert.
//
// Revision: V0.2
// Modified: 14-12-2026

function nodemcu_codegen(scs_m, codegen_dir, model_name, stream_hz)
    stream_given = exists("stream_hz", "local");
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
    // Linux: de nodemcu_*-functies worden pas bij het laden opgezocht, er hoeft
    // niets extra's gelinkt te worden. Windows: een DLL moet bij het linken
    // compleet zijn, dus daar linken we tegen de toolbox-DLL.
    extra_libs = "";
    if getos() == "Windows" then
        extra_libs = nm_toolbox_lib();
        // De standaardversie laadt extra DLL's nog een keer. De toolbox-DLL is
        // al geladen (nodemcu_loader.sce); een tweede keer laden zou het
        // opnieuw bouwen ervan in dezelfde sessie blokkeren.
        prot = funcprot();
        funcprot(0);        // geen waarschuwing over het vervangen
        function ok = link_olibs(libs, rpat)
            ok = %t;
        endfunction
        funcprot(prot);
    end
    // Antwoorden voor de dialoog van de codegeneratie (naam, map, extra libs).
    // Scilab zoekt functies dynamisch op, dus deze lokale versie wordt
    // gebruikt door de aangeroepen codegeneratie.
    function str = x_mdialog(desc, labels, ini)
        str = [model_name; codegen_dir; extra_libs];
    endfunction
    %scicos_prob = %f;
    %scicos_debug_gr = %f;
    [ok, XX] = do_compile_superblock42(scs_m.objs(ksb), [], [], %f);
    if ~ok then
        error("nodemcu_codegen: de codegeneratie is mislukt (zie de meldingen hierboven).");
    end
    mprintf("Code gegenereerd in %s\n", codegen_dir);

    // ---- target klaarzetten ------------------------------------------------
    if stream_given then
        nodemcu_prepare_target(scs_m, codegen_dir, model_name, stream_hz);
    else
        // streamfrequentie uit het blok NODEMCU_COMM, of anders 100 Hz
        nodemcu_prepare_target(scs_m, codegen_dir, model_name);
    end
endfunction

// ---------------------------------------------------------------------------
// Windows: pad van de import-bibliotheek van de toolbox, zonder extensie (die
// voegt Scilab zelf toe: .a voor MinGW, .lib voor Visual Studio)
function base = nm_toolbox_lib()
    [linked, ilib] = c_link("nodemcu_adc");
    if ~linked then
        error("nodemcu_codegen: de C-bibliotheek van de toolbox is niet geladen; voer eerst nodemcu_loader.sce uit.");
    end
    if ~exists("dynamic_linkwindowslib") then
        load("SCI/modules/dynamic_link/macros/windows/lib");
    end
    if dlwGetMakefileExt() == ".mak" then
        ext = ".lib";       // Visual Studio
    else
        ext = ".a";         // MinGW
    end
    [m, p] = libraryinfo("nodemcu_xcoslib");
    src_dir = fullpath(fullfile(p, "..", "src", "c"));
    if ~isfile(fullfile(src_dir, "libnodemcu_xcos" + ext)) then
        error(msprintf("nodemcu_codegen: libnodemcu_xcos%s niet gevonden in %s. De toolbox is met een andere compiler gebouwd; voer nodemcu_builder.sce en nodemcu_loader.sce opnieuw uit.", ext, src_dir));
    end
    // korte padnaam: de makefile zet geen aanhalingstekens om dit pad
    base = fullfile(getshortpathname(src_dir), "libnodemcu_xcos");
endfunction
