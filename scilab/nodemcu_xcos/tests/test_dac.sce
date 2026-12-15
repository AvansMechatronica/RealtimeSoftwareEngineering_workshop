// test_dac.sce
//
// Test van de analoge uitgangen (NODEMCU_DAC, 2x MCP4922), kanaal 0..3.
//
//   uitgang = patroon * golfvorm + handwaarde
//
//   golfvormen: 0 = driehoek, 1 = zaagtand, 2 = blok, 3 = sinus (zoals
//   workspace/tests/analog_output), amplitude A en frequentie f
//   scope 1: de vier ingestelde spanningen
//
// Live: patroon (0..1) en dac0..dac3 (-10..+10 V). Meten met een multimeter:
// zet patroon op 0 en geef elk kanaal een vaste spanning.
//
// J5: kanaal 0..3 = pin 1, 2, 3, 4; GND = pin 6, 7, 8, 9; pin 5 = 2,5 V referentie
// LET OP: de uitgangen bewegen direct na de start. Koppel eerst een
// motorversterker los.
//
// Gebruik: exec nodemcu_loader.sce; daarna exec dit script. Zie README.md.

if ~exists("NODEMCU_PWM") then
    error("Laad eerst de bibliotheek: exec(""<pad>/scilab/nodemcu_xcos/nodemcu_loader.sce"", -1)");
end
here = get_absolute_file_path("test_dac.sce");
exec(fullfile(here, "..", "examples", "nodemcu_voorbeeld_lib.sci"), -1);
exec(fullfile(here, "nodemcu_test_lib.sci"), -1);

context = nmt_context([
    "A        = 5;       // amplitude van de golfvormen [V]"
    "f        = 1;       // frequentie van de golfvormen [Hz]"
    "patroon_start = 1;  // beginwaarde van patroon: 1 = golfvormen aan, 0 = uit"
]);

[d, kclk] = nmv_inner_new();
gens = list(nmt_gen(3, "A", "f", "0", "0"), nmt_gen(4, "A", "f", "0", "0"), ..
            nmt_gen(2, "A", "f", "0", "0"), nmt_gen(1, "A", "f", "0", "0"));
[d, ksum, rows] = nmt_stimulus(d, gens, "dac" + string(0:3), -10, 10);
[d, kdac] = nmv_add(d, nmv_dac(0:3), 560, 90);      // ingang op y = 110
[d, ko1]  = nmv_add(d, nmv_out(1), 560, 180);       // ingang op y = 190
[d, s]    = nmv_split(d, [ksum, 1], 500, 110);
d = nmv_link(d, [s, 1], [kdac, 1]);
d = nmv_link(d, [s, 2], [ko1, 1], [500, 190]);
rows(1)(2) = [rows(1)(2), kdac];
d = nmv_clockbus(d, [kclk, 1], rows);

sb = nmv_superblock(d, "HIL", 4);
scs_m = nmv_toplevel(sb, list(list(-11, 11, "DAC 0..3 [V]", 3)), ..
                     context, 3, "Test NODEMCU_DAC");

f = fullfile(here, "test_dac.zcos");
nmv_finish(scs_m, f);
xcos(f);
