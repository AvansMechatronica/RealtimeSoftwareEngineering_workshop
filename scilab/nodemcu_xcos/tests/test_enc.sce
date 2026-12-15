// test_enc.sce
//
// Test van de encoderingangen (NODEMCU_ENC, LS7366R), kanaal 0 en 1.
//
//   scope 1: tellerstand van kanaal 0 en 1
//   scope 2: dezelfde waarden in omwentelingen (tellerstand / ppr)
//
// J7: kanaal 0: A = pin 1, B = pin 6, index = pin 2
//     kanaal 1: A = pin 3, B = pin 8, index = pin 4
//     +5 V = pin 5, GND = pin 7, 9
// Zet ppr in de context op het aantal pulsen per omwenteling van je encoder.
// Het model stuurt geen uitgangen aan. In de simulatie op de pc is alles 0.
//
// Gebruik: exec nodemcu_loader.sce; daarna exec dit script. Zie README.md.

if ~exists("NODEMCU_PWM") then
    error("Laad eerst de bibliotheek: exec(""<pad>/scilab/nodemcu_xcos/nodemcu_loader.sce"", -1)");
end
here = get_absolute_file_path("test_enc.sce");
exec(fullfile(here, "..", "examples", "nodemcu_voorbeeld_lib.sci"), -1);
exec(fullfile(here, "nodemcu_test_lib.sci"), -1);

context = nmt_context("ppr      = 500;     // tellen per omwenteling (pulsen x telmodus, standaard x1)");

[d, kclk] = nmv_inner_new();
[d, kmux, ym, rows] = nmt_column(d, list(nmt_enc(0), nmt_enc(1)), 90);      // uitgang op y = 150
ym = nmv_pout(d, kmux, 1)(2);
[d, ko1] = nmv_add(d, nmv_out(1), 420, ym - 10);
[d, kg]  = nmv_add(d, nmv_gain("1/ppr", 1 / 500), 300, ym + 50);
[d, ko2] = nmv_add(d, nmv_out(2), 420, ym + 60);
[d, s]   = nmv_split(d, [kmux, 1], 260, ym);
d = nmv_link(d, [s, 1], [ko1, 1]);
d = nmv_link(d, [s, 2], [kg, 1], [260, ym + 70]);
d = nmv_link(d, [kg, 1], [ko2, 1]);
d = nmv_clockbus(d, [kclk, 1], rows);

sb = nmv_superblock(d, "HIL", [2; 2]);
scs_m = nmv_toplevel(sb, list(list(-1000, 1000, "tellerstand ENC 0 en 1", 2), ..
                              list(-2, 2, "omwentelingen ENC 0 en 1", 2)), ..
                     context, 2, "Test NODEMCU_ENC");

f = fullfile(here, "test_enc.zcos");
nmv_finish(scs_m, f);
xcos(f);
