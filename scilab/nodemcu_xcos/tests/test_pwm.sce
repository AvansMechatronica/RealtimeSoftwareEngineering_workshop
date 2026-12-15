// test_pwm.sce
//
// Test van de PWM-uitgangen (NODEMCU_PWM), alle 6 bits op connector J9.
//
//   duty cycle = patroon * sinus (0..1) + handwaarde
//
//   De zes uitgangen dimmen na elkaar op en neer; op de leds van het shield
//   zie je een golf lopen van bit 0 naar bit 5.
//   scope 1: de zes ingestelde duty cycles, 1 = 100 %
//
// Live: patroon (0..1) en pwm0..pwm5 (0..1). Eén uitgang met de hand testen:
// zet patroon op 0 en bijv. pwm5 op 0.4 (40 %).
//
// J9: bit 0..5 = pin 1, 6, 2, 7, 3, 8; GND = pin 4, 5, 9; 0-5 V
// LET OP: alle uitgangen geven direct na de start PWM. Koppel eerst H-bruggen
// en motorversterkers los. Een lamp test je via een MOSFET-module.
//
// Gebruik: exec nodemcu_loader.sce; daarna exec dit script. Zie README.md.

if ~exists("NODEMCU_PWM") then
    error("Laad eerst de bibliotheek: exec(""<pad>/scilab/nodemcu_xcos/nodemcu_loader.sce"", -1)");
end
here = get_absolute_file_path("test_pwm.sce");
exec(fullfile(here, "..", "examples", "nodemcu_voorbeeld_lib.sci"), -1);
exec(fullfile(here, "nodemcu_test_lib.sci"), -1);

context = nmt_context([
    "f_dim    = 0.5;     // dimfrequentie [Hz]"
    "f_pwm    = 1000;    // PWM-frequentie [Hz]"
    "max_duty = 1;       // begrenzing van de duty cycle, 0..1"
    "patroon_start = 1;  // beginwaarde van patroon: 1 = dimmen, 0 = alles uit"
]);

[d, kclk] = nmv_inner_new();
gens = list();
for k = 0:5
    gens($+1) = nmt_gen(1, "0.5", "f_dim", "0.5", string(-60 * k));
end
[d, ksum, rows] = nmt_stimulus(d, gens, "pwm" + string(0:5), 0, 1);
pwm = nmv_pwm(0:5, "1", 1);
pwm.graphics.exprs(3:4) = ["f_pwm"; "max_duty"];
[d, kpwm] = nmv_add(d, pwm, 560, 90);               // ingang op y = 110
[d, ko1]  = nmv_add(d, nmv_out(1), 560, 180);       // ingang op y = 190
[d, s]    = nmv_split(d, [ksum, 1], 500, 110);
d = nmv_link(d, [s, 1], [kpwm, 1]);
d = nmv_link(d, [s, 2], [ko1, 1], [500, 190]);
rows(1)(2) = [rows(1)(2), kpwm];
d = nmv_clockbus(d, [kclk, 1], rows);

sb = nmv_superblock(d, "HIL", 6);
scs_m = nmv_toplevel(sb, list(list(-0.1, 1.1, "duty cycle DO 0..5 (1 = 100 %)", 4)), ..
                     context, 4, "Test NODEMCU_PWM");
scs_m = nmt_stream(scs_m, 50);      // 6 waarden

f = fullfile(here, "test_pwm.zcos");
nmv_finish(scs_m, f);
xcos(f);
