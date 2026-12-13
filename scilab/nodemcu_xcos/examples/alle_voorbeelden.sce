// alle_voorbeelden.sce
//
// Zet alle voorbeeldscripts (voorbeeld*.sce) in deze map om naar
// Xcos-diagrammen (.zcos), in dezelfde map.
//
// Gebruik (in de Scilab-console):
//   exec("<repo>/scilab/nodemcu_xcos/examples/alle_voorbeelden.sce", -1);
//
// Standaard worden de diagrammen alleen aangemaakt, niet geopend. Wil je ze
// ook allemaal in Xcos openen, zet dan vooraf:
//   nmv_open = %t;
//
// De NodeMCU-bibliotheek wordt automatisch geladen als dat nog niet gebeurd
// is (nodemcu_loader.sce). Is de bibliotheek nog nooit gebouwd, voer dan eerst
// nodemcu_builder.sce uit.
//
// Revision: V0.1
// Modified: 13-12-2026

nmv_dir = get_absolute_file_path("alle_voorbeelden.sce");

// ---- bibliotheek laden indien nodig -----------------------------------------
if ~exists("NODEMCU_CLK") then
    nmv_loader = fullfile(nmv_dir, "..", "nodemcu_loader.sce");
    if ~isfile(fullfile(nmv_dir, "..", "macros", "lib")) then
        error("De NodeMCU-bibliotheek is nog niet gebouwd. Voer eerst nodemcu_builder.sce uit.");
    end
    exec(nmv_loader, -1);
end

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
nmv_files = gsort(findfiles(nmv_dir, "voorbeeld*.sce"), "g", "i");
nmv_ok = [];
nmv_fout = [];
mprintf("\nVoorbeelden omzetten naar Xcos (%d scripts)\n", size(nmv_files, "*"));
nmv_prot = funcprot();
funcprot(0);    // elk voorbeeld laadt de hulpfuncties opnieuw; geen waarschuwingen
for nmv_i = 1:size(nmv_files, "*")
    nmv_f = nmv_files(nmv_i);
    mprintf("\n--- %s\n", nmv_f);
    try
        exec(fullfile(nmv_dir, nmv_f), -1);
        nmv_ok = [nmv_ok; nmv_f];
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

mprintf("\nKlaar: %d gelukt, %d mislukt.\n", size(nmv_ok, "*"), size(nmv_fout, "*"));
if nmv_fout <> [] then
    mprintf("Mislukt: %s\n", strcat(nmv_fout', ", "));
end
mprintf("De .zcos-bestanden staan in %s\n", nmv_dir);
if ~nmv_open then
    mprintf("Openen: xcos(""%s"")  (of zet nmv_open = %%t en voer dit script opnieuw uit)\n", ..
            fullfile(nmv_dir, "voorbeeld1_io_test.zcos"));
end
clear nmv_dir nmv_loader nmv_files nmv_ok nmv_fout nmv_i nmv_f nmv_prot
