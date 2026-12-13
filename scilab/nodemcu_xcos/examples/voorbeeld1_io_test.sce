// voorbeeld1_io_test.sce
//
// I/O-test: controleer de bedrading en de timing van het board.
//
//   ADC kanaal 0 en 1  --> versterking K --> DAC kanaal 0 en 1
//   DI bit 1, 2, 3     --> DO bit 2, 3, 4
//
//   scope 1: ADC 0 en 1     scope 2: DI 1..3
//
// Op het board: zet een spanning (functiegenerator) op ADC 0/1 en meet de DAC
// met een oscilloscoop; de vertraging is maximaal één klokperiode.
// DO bit 0 en 1 (ESCON enable/power-on) worden bewust NIET gebruikt.
//
// Gebruik: exec nodemcu_loader.sce; daarna exec dit script.

if ~exists("NODEMCU_ADC") then
    error("Laad eerst de bibliotheek: exec(""<pad>/scilab/nodemcu_xcos/nodemcu_loader.sce"", -1)");
end
here = get_absolute_file_path("voorbeeld1_io_test.sce");
exec(fullfile(here, "nodemcu_voorbeeld_lib.sci"), -1);

context = [
    "T       = 0.001;   // klokperiode [s]"
    "clk_bit = 0;       // DI-bit van de klokgenerator"
    "clk_bron = 0;       // klokbron: 0 = J11-ingang (klokgenerator J6), 1 = interne timer"
    "verbinding = 0;     // live verbinding: 0 = USB (bridge), 1 = WiFi-netwerk, 2 = hotspot (zie blok VERBINDING)"
    "K       = 1;       // versterking ADC -> DAC"
];

[d, kclk] = nmv_inner_new();

// rij 1: ADC -> K -> DAC          rij 2: DI -> DO
[d, kadc] = nmv_add(d, nmv_adc([0 1]), 60, 90);           // uitgang op y = 110
[d, kk]   = nmv_add(d, nmv_gain("K", 1), 220, 90);
[d, kdac] = nmv_add(d, nmv_dac([0 1]), 320, 90);
[d, ko1]  = nmv_add(d, nmv_out(1), 320, 160);             // ingang op y = 170
[d, kdi]  = nmv_add(d, nmv_di([1 2 3]), 60, 230);         // uitgang op y = 250
[d, kdo]  = nmv_add(d, nmv_do([2 3 4], "0.5", 0.5), 320, 230);
[d, ko2]  = nmv_add(d, nmv_out(2), 320, 300);             // ingang op y = 310

[d, s1] = nmv_split(d, [kadc, 1], 170, 110);
d = nmv_link(d, [s1, 1], [kk, 1]);
d = nmv_link(d, [s1, 2], [ko1, 1], [170, 170]);
d = nmv_link(d, [kk, 1], [kdac, 1]);
[d, s2] = nmv_split(d, [kdi, 1], 170, 250);
d = nmv_link(d, [s2, 1], [kdo, 1]);
d = nmv_link(d, [s2, 2], [ko2, 1], [170, 310]);

d = nmv_clockbus(d, [kclk, 1], list(list(70, [kadc, kdac]), list(210, [kdi, kdo])));

sb = nmv_superblock(d, "HIL", [2; 3]);
scs_m = nmv_toplevel(sb, list(list(-11, 11, "ADC 0 en 1 [V]", 0.1), ..
                              list(-0.5, 1.5, "DI bit 1..3", 0.1)), ..
                     context, 1, "Voorbeeld 1: I/O-test");

f = fullfile(here, "voorbeeld1_io_test.zcos");
nmv_finish(scs_m, f);
xcos(f);
