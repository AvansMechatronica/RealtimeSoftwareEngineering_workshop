// example5_scopemeter.sce
//
// Scope-meter: het board als eenvoudige 4-kanaals oscilloscoop met
// logic-analyzer.
//
//   ADC kanaal 0..3   --> scope 1 (4 sporen, -10..+10 V)
//   DI bit 1..3       --> scope 2 (logische niveaus)
//
// Op het board gaan de signalen naar Teleplot (zie de documentatie,
// "Realtime-gedrag en scopes"). Bemonstering = klokfrequentie (500 Hz bij
// T = 2 ms); getoond wordt met de streamfrequentie (standaard 100 Hz, in te
// stellen met het 4e argument van nodemcu_prepare_target). Volgens Nyquist
// zie je dan signalen tot ongeveer de helft van die streamfrequentie goed.
//
// Op de pc zijn de ingangen in de simulatie 0 (er is geen hardware). Sluit
// op het board bijvoorbeeld de signaalgenerator uit voorbeeld 6 aan, of een
// functiegenerator.
//
// Gebruik: exec nodemcu_loader.sce; daarna exec dit script.

if ~exists("NODEMCU_ADC") then
    error("Laad eerst de bibliotheek: exec(""<pad>/scilab/nodemcu_xcos/nodemcu_loader.sce"", -1)");
end
here = get_absolute_file_path("example5_scopemeter.sce");
exec(fullfile(here, "nodemcu_voorbeeld_lib.sci"), -1);

context = [
    "T       = 0.002;   // bemonsteringsperiode = klokperiode [s]"
    "clk_bit = 0;       // DI-bit van de klokgenerator"
    "clk_bron = 1;       // klokbron: 1 = interne timer, 0 = J11-ingang (klokgenerator J6, dan T = 0.001 met J6 pin 7)"
    "verbinding = 0;     // live verbinding: 0 = USB (bridge), 1 = WiFi-netwerk, 2 = hotspot (zie blok VERBINDING)"
];

[d, kclk] = nmv_inner_new();

[d, kadc] = nmv_add(d, nmv_adc([0 1 2 3]), 60, 90);      // uit y = 110
[d, ko1]  = nmv_add(d, nmv_out(1), 200, 100);            // in  y = 110
[d, kdi]  = nmv_add(d, nmv_di([1 2 3]), 60, 170);        // uit y = 190
[d, ko2]  = nmv_add(d, nmv_out(2), 200, 180);            // in  y = 190

d = nmv_link(d, [kadc, 1], [ko1, 1]);
d = nmv_link(d, [kdi, 1], [ko2, 1]);

d = nmv_clockbus(d, [kclk, 1], list(list(70, kadc), list(150, kdi)));

sb = nmv_superblock(d, "HIL", [4; 3]);
scs_m = nmv_toplevel(sb, list(list(-11, 11, "ADC 0..3 [V]", 1), ..
                              list(-0.5, 1.5, "DI bit 1..3", 1)), ..
                     context, 2, "Voorbeeld 5: scope-meter");

f = fullfile(here, "example5_scopemeter.zcos");
nmv_finish(scs_m, f);
xcos(f);
