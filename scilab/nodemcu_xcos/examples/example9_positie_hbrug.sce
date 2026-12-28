// example9_positie_hbrug.sce
//
// Positieregeling van een motor met encoder, zoals voorbeeld 3, maar de motor
// wordt aangestuurd met PWM via een H-brug op de digitale uitgangen.
//
//   positie = ENC kanaal 0 * 2*pi/ppr        [rad]
//   u       = PD(ref_pos - positie), +-Vm    --> NODEMCU_HBRIDGE
//             u = Vm geeft 100 % duty cycle; bij stoppen gaan de uitgangen laag
//
//   scope 1: ref en positie     scope 2: stuurspanning u
//
// Vm is de voedingsspanning van de H-brug. Zo blijven Kp en Kd in volt, net
// als bij een gewone motorversterker.
//
// Simulatie op de pc: H-brug met eerste bit 0 telt op bij encoder 0 (grof
// integrerend motormodel), dus je ziet een stapresponsie naar ref_pos.
// De motor beweegt direct na de start. Stem Kp/Kd op het echte board
// voorzichtig af (begin laag)!
//
// IBT-4 in plaats van L298N: zet in de context brug_type = 2 en
// brug_bits = [0 1]. IBT-2: brug_type = 3 en brug_bits = [0 1 2]
// (RPWM, LPWM, R_EN en L_EN samen).
//
// Gebruik: exec nodemcu_loader.sce; daarna exec dit script.

if ~exists("NODEMCU_HBRIDGE") then
    error("Laad eerst de bibliotheek: exec(""<pad>/scilab/nodemcu_xcos/nodemcu_loader.sce"", -1)");
end
here = get_absolute_file_path("example9_positie_hbrug.sce");
exec(fullfile(here, "nodemcu_voorbeeld_lib.sci"), -1);

context = [
    "T       = 0.002;     // klokperiode [s]"
    "clk_bit = 0;         // DI-bit van de klokgenerator"
    "clk_bron = 1;       // klokbron: 1 = interne timer, 0 = J11-ingang (klokgenerator J6, dan T = 0.001 met J6 pin 7)"
    "verbinding = 0;     // live verbinding: 0 = USB (bridge), 1 = WiFi-netwerk, 2 = hotspot (zie blok VERBINDING)"
    "Vm      = 12;        // voedingsspanning van de H-brug [V]"
    "brug_type = 1;         // 1 = L298N (EN, IN1, IN2), 2 = IBT-4 (IN1, IN2)"
    "brug_bits = [0 1 2];   // DO-bits van de H-brug"
    "ppr     = 500;       // encoderpulsen per omwenteling (x telmodus)"
    "ref_pos = 2*%pi;     // gewenste positie [rad]"
    "Kp      = 20;        // [V/rad]"
    "Kd      = 0;         // [V s/rad]"
    "// PD als overdrachtsfunctie in z (%z = de variabele z), gebruikt in het DLR-blok"
    "PDnum   = (Kp+Kd/T)*%z - Kd/T;"
    "PDden   = %z;"
];

[d, kclk] = nmv_inner_new();

enc = NODEMCU_ENC("define");
enc.graphics.exprs = ["0"; "2*%pi/ppr"; "1"];
enc.model.ipar = [0; 1];
enc.model.rpar = 2 * %pi / 500;

sat = nmv_sat(12, -12);
sat.graphics.exprs(1:2) = ["Vm"; "-Vm"];
brug = nmv_hbridge(1, [0 1 2], "Vm", 12);
brug.graphics.exprs(1:2) = ["brug_type"; "brug_bits"];

// regellus op y = 130: SUM -> PD -> begrenzer -> H-brug
[d, kref] = nmv_add(d, nmv_const("ref_pos", 2 * %pi), 80, 100);    // uit y = 120
[d, kenc] = nmv_add(d, enc, 60, 240);                              // uit y = 260
[d, ksum] = nmv_add(d, SUMMATION("define"), 300, 100);             // in 120/140, uit 130
[d, kpd]  = nmv_add(d, nmv_dlr("PDnum", "PDden"), 380, 100);
[d, ksat] = nmv_add(d, sat, 480, 110);
[d, kbrug] = nmv_add(d, brug, 600, 110);
// scope-signalen
mux = nmv_mux(2); mux.graphics.sz = [10, 40];
[d, kmux] = nmv_add(d, mux, 400, 230);
[d, ko1]  = nmv_add(d, nmv_out(1), 450, 240);
[d, ko2]  = nmv_add(d, nmv_out(2), 640, 190);

[d, s1] = nmv_split(d, [kref, 1], 250, 120);
d = nmv_link(d, [s1, 1], [ksum, 1]);
d = nmv_link(d, [s1, 2], [kmux, 1], [250, 240]);
[d, s2] = nmv_split(d, [kenc, 1], 280, 260);
d = nmv_link(d, [s2, 1], [ksum, 2], [280, 140]);
d = nmv_link(d, [s2, 2], [kmux, 2]);
d = nmv_link(d, [ksum, 1], [kpd, 1]);
d = nmv_link(d, [kpd, 1], [ksat, 1]);
[d, s3] = nmv_split(d, [ksat, 1], 560, 130);
d = nmv_link(d, [s3, 1], [kbrug, 1]);
d = nmv_link(d, [s3, 2], [ko2, 1], [560, 200]);
d = nmv_link(d, [kmux, 1], [ko1, 1]);

d = nmv_clockbus(d, [kclk, 1], list(list(70, [kpd, kbrug]), list(220, kenc)));

sb = nmv_superblock(d, "HIL", [2; 1]);
scs_m = nmv_toplevel(sb, list(list(-1, 8, "ref en positie [rad]", 1), ..
                              list(-13, 13, "stuurspanning u [V]", 1)), ..
                     context, 3, "Voorbeeld 9: positieregeling met H-brug");

f = fullfile(here, "example9_positie_hbrug.zcos");
nmv_finish(scs_m, f);
xcos(f);
