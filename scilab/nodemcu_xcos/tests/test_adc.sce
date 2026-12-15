// test_adc.sce
//
// Test van de analoge ingangen (NODEMCU_ADC, MCP3208), alle 8 kanalen.
//
//   scope 1: kanaal 0..3, connector J3, -10..+10 V
//   scope 2: kanaal 4..7, op het shield zelf, 0..2,5 V
//            4 = potmeter RV1, 5 = potmeter RV2, 6 = drukknop B1, 7 = drukknop B2
//
// J3: kanaal 0, 1, 2, 3 = pin 5, 4, 3, 2; GND = pin 1, 6, 7, 8, 9
// Het model stuurt geen uitgangen aan. In de simulatie op de pc is alles 0.
//
// Gebruik: exec nodemcu_loader.sce; daarna exec dit script. Zie README.md.

if ~exists("NODEMCU_PWM") then
    error("Laad eerst de bibliotheek: exec(""<pad>/scilab/nodemcu_xcos/nodemcu_loader.sce"", -1)");
end
here = get_absolute_file_path("test_adc.sce");
exec(fullfile(here, "..", "examples", "nodemcu_voorbeeld_lib.sci"), -1);
exec(fullfile(here, "nodemcu_test_lib.sci"), -1);

context = nmt_context([]);

[d, kclk] = nmv_inner_new();
[d, ka]  = nmv_add(d, nmv_adc(0:3), 60, 90);        // uitgang op y = 110
[d, kb]  = nmv_add(d, nmv_adc(4:7), 60, 190);       // uitgang op y = 210
[d, ko1] = nmv_add(d, nmv_out(1), 200, 100);
[d, ko2] = nmv_add(d, nmv_out(2), 200, 200);
d = nmv_link(d, [ka, 1], [ko1, 1]);
d = nmv_link(d, [kb, 1], [ko2, 1]);
d = nmv_clockbus(d, [kclk, 1], list(list(70, ka), list(170, kb)));

sb = nmv_superblock(d, "HIL", [4; 4]);
scs_m = nmv_toplevel(sb, list(list(-11, 11, "ADC 0..3 [V]", 2), ..
                              list(-0.1, 2.7, "ADC 4..7 [V]", 2)), ..
                     context, 2, "Test NODEMCU_ADC");
scs_m = nmt_stream(scs_m, 50);      // 8 waarden

f = fullfile(here, "test_adc.zcos");
nmv_finish(scs_m, f);
xcos(f);
