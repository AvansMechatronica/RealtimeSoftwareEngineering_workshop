// test_do.sce
//
// Test van de digitale uitgangen (NODEMCU_DO), alle 6 bits op connector J9.
//
//   uitgang = patroon * teller + handwaarde, hoog als dit groter is dan 0.5
//
//   De zes bits tellen binair van 0 tot 63: bit 0 knippert met f0, elk
//   volgend bit half zo snel. Zo herken je elk bit aan zijn frequentie.
//   scope 1: de bits boven elkaar; bit k is 2k (laag) of 2k+1 (hoog)
//
// Live: patroon (0 of 1) en do0..do5 (0 of 1). Eén uitgang met de hand
// testen: zet patroon op 0 en bijv. do3 op 1.
//
// J9: bit 0..5 = pin 1, 6, 2, 7, 3, 8; GND = pin 4, 5, 9; 0-5 V
// LET OP: de uitgangen schakelen direct na de start. Koppel eerst H-bruggen
// en motorversterkers los; de leds op het shield tonen de uitgangen.
//
// Gebruik: exec nodemcu_loader.sce; daarna exec dit script. Zie README.md.

if ~exists("NODEMCU_PWM") then
    error("Laad eerst de bibliotheek: exec(""<pad>/scilab/nodemcu_xcos/nodemcu_loader.sce"", -1)");
end
here = get_absolute_file_path("test_do.sce");
exec(fullfile(here, "..", "examples", "nodemcu_voorbeeld_lib.sci"), -1);
exec(fullfile(here, "nodemcu_test_lib.sci"), -1);

context = nmt_context([
    "f0       = 2;       // knipperfrequentie van bit 0 [Hz]"
    "patroon_start = 1;  // beginwaarde van patroon: 1 = tellen, 0 = alles laag"
]);

[d, kclk] = nmv_inner_new();
gens = list();
for k = 0:5
    // blokgolf 0/1 die laag begint (beginfase 180 graden)
    gens($+1) = nmt_gen(2, "0.5", msprintf("f0/%d", 2^k), "0.5", "180");
end
[d, ksum, rows] = nmt_stimulus(d, gens, "do" + string(0:5), 0, 1);
[d, kdo] = nmv_add(d, nmv_do(0:5, "0.5", 0.5), 560, 90);    // ingang op y = 110
[d, s]   = nmv_split(d, [ksum, 1], 500, 110);
d = nmv_link(d, [s, 1], [kdo, 1]);
d = nmt_stack(d, [s, 2], 6, 530, 180, 1, 500);
rows(1)(2) = [rows(1)(2), kdo];
d = nmv_clockbus(d, [kclk, 1], rows);

sb = nmv_superblock(d, "HIL", 6);
scs_m = nmv_toplevel(sb, list(list(-0.5, 11.5, "DO bit 0..5 (bit k: 2k = laag, 2k+1 = hoog)", 16)), ..
                     context, 16, "Test NODEMCU_DO");
scs_m = nmt_stream(scs_m, 50);      // 6 waarden

f = fullfile(here, "test_do.zcos");
nmv_finish(scs_m, f);
xcos(f);
