// example8_pwm.sce
//
// PWM op de digitale uitgangen: een lamp die op en neer dimt, en een motor
// in twee richtingen waarvan je de snelheid live instelt.
//
//   sinus 0..1 (NODEMCU_GEN)     --> NODEMCU_PWM,     DO bit 5 (lamp)
//   "snelheid" (NODEMCU_PARAM)   --> NODEMCU_HBRIDGE, DO bit 0, 1, 2 (L298N)
//
//   scope 1: lampintensiteit en motorsnelheid, 1 = 100 %
//
// De motor staat stil bij de start. Op het board verander je de snelheid met
//   nodemcu_live()                 (schuifregelaar), of
//   nodemcu_set("snelheid", 0.3)   (-1..1, het teken is de draairichting)
// Zonder aangesloten modules kun je de uitgangen volgen op de zes leds van
// het shield.
//
// IBT-4 in plaats van L298N: zet in de context brug_type = 2 en
// brug_bits = [0 1]. IBT-2: brug_type = 3 en brug_bits = [0 1 2]
// (RPWM, LPWM, R_EN en L_EN samen).
//
// Gebruik: exec nodemcu_loader.sce; daarna exec dit script.

if ~exists("NODEMCU_PWM") then
    error("Laad eerst de bibliotheek: exec(""<pad>/scilab/nodemcu_xcos/nodemcu_loader.sce"", -1)");
end
here = get_absolute_file_path("example8_pwm.sce");
exec(fullfile(here, "nodemcu_voorbeeld_lib.sci"), -1);

context = [
    "T        = 0.002;   // klokperiode [s]"
    "clk_bit  = 0;       // DI-bit van de klokgenerator"
    "clk_bron = 1;       // klokbron: 1 = interne timer, 0 = J11-ingang (klokgenerator J6, dan T = 0.001 met J6 pin 7)"
    "verbinding = 0;     // live verbinding: 0 = USB (bridge), 1 = WiFi-netwerk, 2 = hotspot (zie blok VERBINDING)"
    "f_lamp   = 0.5;     // dimfrequentie van de lamp [Hz]"
    "brug_type = 1;          // 1 = L298N (EN, IN1, IN2), 2 = IBT-4 (IN1, IN2)"
    "brug_bits = [0 1 2];    // DO-bits van de H-brug"
];

[d, kclk] = nmv_inner_new();

// sinus van 0 tot 1 (amplitude 0.5, offset 0.5)
gen = nmv_gen(1, "0.5", "f_lamp", 0.5, 0.5);
gen.graphics.exprs(4) = "0.5";
gen.model.rpar(3) = 0.5;

brug = nmv_hbridge(1, [0 1 2], "1", 1);
brug.graphics.exprs(1:2) = ["brug_type"; "brug_bits"];

[d, kgen]  = nmv_add(d, gen, 60, 90);                                // uit y = 110
[d, kpwm]  = nmv_add(d, nmv_pwm(5, "1", 1), 320, 90);
[d, kpar]  = nmv_add(d, nmv_param("snelheid", 0, -1, 1, 0), 60, 230); // uit y = 250
[d, kbrug] = nmv_add(d, brug, 320, 230);
mux = nmv_mux(2); mux.graphics.sz = [10, 40];
[d, kmux]  = nmv_add(d, mux, 320, 310);                              // in 320/340, uit 330
[d, ko1]   = nmv_add(d, nmv_out(1), 380, 320);

[d, s1] = nmv_split(d, [kgen, 1], 200, 110);
d = nmv_link(d, [s1, 1], [kpwm, 1]);
d = nmv_link(d, [s1, 2], [kmux, 1], [200, 320]);
[d, s2] = nmv_split(d, [kpar, 1], 170, 250);
d = nmv_link(d, [s2, 1], [kbrug, 1]);
d = nmv_link(d, [s2, 2], [kmux, 2], [170, 340]);
d = nmv_link(d, [kmux, 1], [ko1, 1]);

d = nmv_clockbus(d, [kclk, 1], list(list(70, [kgen, kpwm]), list(210, [kpar, kbrug])));

sb = nmv_superblock(d, "HIL", 2);
scs_m = nmv_toplevel(sb, list(list(-1.1, 1.1, "lamp en snelheid (1 = 100 %)", 4)), ..
                     context, 4, "Voorbeeld 8: PWM voor lamp en motor");

f = fullfile(here, "example8_pwm.zcos");
nmv_finish(scs_m, f);
xcos(f);
