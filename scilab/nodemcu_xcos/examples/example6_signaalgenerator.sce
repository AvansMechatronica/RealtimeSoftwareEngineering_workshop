// example6_signaalgenerator.sce
//
// Analoge signaalgenerator: vier golfvormen op de vier DAC-uitgangen.
//
//   DAC 0: sinus      DAC 1: blok      DAC 2: driehoek      DAC 3: zaagtand
//
// Amplitude A en frequentie f staan in de context. De golfvorm wordt bij
// elke klokflank opnieuw berekend, dus de DAC-uitgang is een trap met
// stapjes van T (2 ms): houd f ruim onder 1/(2T); voor een mooie sinus
// minstens ~20 punten per periode, dus f < 1/(20 T) = 25 Hz bij T = 2 ms.
//
//   scope 1: de vier golfvormen
//
// Op het board meet je de uitgangen met een oscilloscoop, of je verbindt
// DAC 0..3 met ADC 0..3 en bekijkt ze met voorbeeld 5.
//
// Gebruik: exec nodemcu_loader.sce; daarna exec dit script.

if ~exists("NODEMCU_GEN") then
    error("Laad eerst de bibliotheek: exec(""<pad>/scilab/nodemcu_xcos/nodemcu_loader.sce"", -1)");
end
here = get_absolute_file_path("example6_signaalgenerator.sce");
exec(fullfile(here, "nodemcu_voorbeeld_lib.sci"), -1);

context = [
    "T       = 0.002;   // klokperiode [s]"
    "clk_bit = 0;       // DI-bit van de klokgenerator"
    "clk_bron = 1;       // klokbron: 1 = interne timer, 0 = J11-ingang (klokgenerator J6, dan T = 0.001 met J6 pin 7)"
    "verbinding = 0;     // live verbinding: 0 = USB (bridge), 1 = WiFi-netwerk, 2 = hotspot (zie blok VERBINDING)"
    "A       = 5;       // amplitude [V] (DAC-bereik -10..+10 V)"
    "f       = 1;       // frequentie [Hz]"
];

[d, kclk] = nmv_inner_new();

// vier generatoren onder elkaar, uitgangen op y = 110, 170, 230, 290
[d, kg1] = nmv_add(d, nmv_gen(1, "A", "f", 5, 1), 60, 90);
[d, kg2] = nmv_add(d, nmv_gen(2, "A", "f", 5, 1), 60, 150);
[d, kg3] = nmv_add(d, nmv_gen(3, "A", "f", 5, 1), 60, 210);
[d, kg4] = nmv_add(d, nmv_gen(4, "A", "f", 5, 1), 60, 270);
// MUX: ingangen op y = 130, 170, 210, 250, uitgang op y = 190
mux = nmv_mux(4); mux.graphics.sz = [10, 200];
[d, kmux] = nmv_add(d, mux, 200, 90);
[d, kdac] = nmv_add(d, nmv_dac([0 1 2 3]), 300, 170);    // in y = 190
[d, ko1]  = nmv_add(d, nmv_out(1), 300, 240);            // in y = 250

d = nmv_link(d, [kg1, 1], [kmux, 1], 160);
d = nmv_link(d, [kg2, 1], [kmux, 2]);
d = nmv_link(d, [kg3, 1], [kmux, 3], 160);
d = nmv_link(d, [kg4, 1], [kmux, 4], 160);
[d, s1] = nmv_split(d, [kmux, 1], 250, 190);
d = nmv_link(d, [s1, 1], [kdac, 1]);
d = nmv_link(d, [s1, 2], [ko1, 1], [250, 250]);

d = nmv_clockbus(d, [kclk, 1], list(list(70, [kg1, kdac]), list(140, kg2), ..
                                    list(200, kg3), list(260, kg4)));

sb = nmv_superblock(d, "HIL", 4);
scs_m = nmv_toplevel(sb, list(list(-6, 6, "DAC 0..3: sinus, blok, driehoek, zaagtand [V]", 3)), ..
                     context, 3, "Voorbeeld 6: signaalgenerator");

f = fullfile(here, "example6_signaalgenerator.zcos");
nmv_finish(scs_m, f);
xcos(f);
