// test_di.sce
//
// Test van de digitale ingangen (NODEMCU_DI), alle 6 bits op connector J11.
//
//   scope 1: de bits boven elkaar; bit k is 2k (laag) of 2k+1 (hoog)
//   scope 2: de zes bits als getal, 0..63 (bit 0 = 1, bit 5 = 32)
//
// J11: bit 0..5 = pin 1, 6, 2, 7, 3, 8; GND = pin 4, 5, 9; 0-5 V
// Het model stuurt geen uitgangen aan. In de simulatie op de pc is alles laag.
//
// Gebruik: exec nodemcu_loader.sce; daarna exec dit script. Zie README.md.

if ~exists("NODEMCU_PWM") then
    error("Laad eerst de bibliotheek: exec(""<pad>/scilab/nodemcu_xcos/nodemcu_loader.sce"", -1)");
end
here = get_absolute_file_path("test_di.sce");
exec(fullfile(here, "..", "examples", "nodemcu_voorbeeld_lib.sci"), -1);
exec(fullfile(here, "nodemcu_test_lib.sci"), -1);

context = nmt_context([]);

[d, kclk] = nmv_inner_new();
[d, kdi]  = nmv_add(d, nmv_di(0:5), 60, 90);                                // uitgang op y = 110
[d, kg]   = nmv_add(d, nmv_gain("2.^(0:5)", 2 .^ (0:5)), 200, 210);         // ingang op y = 230
[d, ko2]  = nmv_add(d, nmv_out(2), 380, 220);
[d, s]    = nmv_split(d, [kdi, 1], 150, 110);
d = nmt_stack(d, [s, 1], 6, 180, 90, 1, []);
d = nmv_link(d, [s, 2], [kg, 1], [150, 230]);
d = nmv_link(d, [kg, 1], [ko2, 1]);
d = nmv_clockbus(d, [kclk, 1], list(list(70, kdi)));

sb = nmv_superblock(d, "HIL", [6; 1]);
scs_m = nmv_toplevel(sb, list(list(-0.5, 11.5, "DI bit 0..5 (bit k: 2k = laag, 2k+1 = hoog)", 2), ..
                              list(-1, 64, "DI als getal", 2)), ..
                     context, 2, "Test NODEMCU_DI");
scs_m = nmt_stream(scs_m, 50);      // 7 waarden

f = fullfile(here, "test_di.zcos");
nmv_finish(scs_m, f);
xcos(f);
