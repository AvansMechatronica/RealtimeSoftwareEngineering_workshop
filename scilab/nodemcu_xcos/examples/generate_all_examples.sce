// generate_all_examples.sce
//
// Zet alle voorbeeldscripts (example*.sce) in deze map om naar
// Xcos-diagrammen (.zcos), in dezelfde map.
//
// Gebruik (in de Scilab-console):
//   exec("<repo>/scilab/nodemcu_xcos/examples/generate_all_examples.sce", -1);
//
// Standaard worden de diagrammen alleen aangemaakt, niet geopend. Wil je ze
// ook allemaal in Xcos openen, zet dan vooraf:
//   nmv_open = %t;
//
// De interface functions (macros/) worden altijd opnieuw gecompileerd en
// geladen. Om de diagrammen daarna te simuleren moet de C-bibliotheek gebouwd
// en geladen zijn (nodemcu_builder.sce en nodemcu_loader.sce).
//
// Revision: V0.1
// Modified: 13-12-2026

nmv_dir = get_absolute_file_path("generate_all_examples.sce");

// ---- interface functions altijd vers laden ---------------------------------
// Voor het maken van de diagrammen zijn alleen de interface functions
// (macros/*.sci) nodig. Die worden hier opnieuw gecompileerd en geladen, zodat
// er nooit een oude versie uit het geheugen wordt gebruikt (bijv. na een
// update van de toolbox in een lopende Scilab-sessie).
nmv_macros = fullpath(fullfile(nmv_dir, "..", "macros"));
if exists("nodemcu_xcoslib") then
    clear(libraryinfo("nodemcu_xcoslib"));
    clear nodemcu_xcoslib
end
genlib("nodemcu_xcoslib", nmv_macros, %t);
nodemcu_xcoslib = lib(nmv_macros);
loadXcosLibs();
loadScicos();

// ---- openen of niet --------------------------------------------------------
if ~exists("nmv_open") then
    nmv_open = %f;
end
// de voorbeeldscripts roepen aan het eind xcos(bestand) aan; tijdelijk
// vervangen door een functie die niets doet als we niet willen openen
if ~nmv_open then
    nmv_prot = funcprot();
    funcprot(0);
    deff("xcos(varargin)", "");
    funcprot(nmv_prot);
end

// ---- alle voorbeelden ------------------------------------------------------
nmv_files = gsort(findfiles(nmv_dir, "example*.sce"), "g", "i");
nmv_ok = [];
nmv_fout = [];
nmv_waarsch = [];
global NMV_EVAL_OK
mprintf("\nVoorbeelden omzetten naar Xcos (%d scripts)\n", size(nmv_files, "*"));
nmv_prot = funcprot();
funcprot(0);    // elk voorbeeld laadt de hulpfuncties opnieuw; geen waarschuwingen
for nmv_i = 1:size(nmv_files, "*")
    nmv_f = nmv_files(nmv_i);
    mprintf("\n--- %s\n", nmv_f);
    try
        NMV_EVAL_OK = %t;
        exec(fullfile(nmv_dir, nmv_f), -1);
        if NMV_EVAL_OK then
            nmv_ok = [nmv_ok; nmv_f];
        else
            nmv_waarsch = [nmv_waarsch; nmv_f];
        end
    catch
        mprintf("FOUT: %s\n", lasterror());
        nmv_fout = [nmv_fout; nmv_f];
    end
end

funcprot(nmv_prot);

// ---- xcos herstellen en samenvatting ---------------------------------------
if ~nmv_open then
    clear xcos      // de echte xcos() uit de Xcos-bibliotheek is weer bruikbaar
end

mprintf("\nKlaar: %d gelukt, %d met waarschuwing, %d mislukt.\n", ..
        size(nmv_ok, "*"), size(nmv_waarsch, "*"), size(nmv_fout, "*"));
if nmv_waarsch <> [] then
    mprintf("Parameters niet geëvalueerd: %s\n", strcat(nmv_waarsch', ", "));
end
if nmv_fout <> [] then
    mprintf("Mislukt: %s\n", strcat(nmv_fout', ", "));
end
mprintf("De .zcos-bestanden staan in %s\n", nmv_dir);
if ~nmv_open then
    mprintf("Openen: xcos(""%s"")  (of zet nmv_open = %%t en voer dit script opnieuw uit)\n", ..
            fullfile(nmv_dir, "example1_io_test.zcos"));
end
clear nmv_dir nmv_macros nmv_files nmv_ok nmv_fout nmv_waarsch nmv_i nmv_f nmv_prot
