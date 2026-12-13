// example3_positie_encoder.sce
//
// Positieregeling van een motor met encoder.
//
//   positie = ENC kanaal 0 * 2*pi/ppr        [rad]
//   u       = PD(ref_pos - positie), +-10 V --> DAC kanaal 0 (stuurspanning
//             naar de motorversterker); bij stoppen gaat de DAC naar 0 V.
//
//   scope 1: ref en positie     scope 2: stuurspanning u
//
// Discrete PD: C(z) = Kp + Kd*(z-1)/(T*z) = [(Kp+Kd/T) z - Kd/T] / z
//
// Simulatie op de pc: de encoder telt op met de DAC 0-spanning (grof
// integrerend motormodel), dus je ziet een stapresponsie naar ref_pos.
// Stem Kp/Kd op het echte board voorzichtig af (begin laag)!
//
// Let op: ppr hangt af van de encoder en de telmodus in qc_7366_lib.cpp
// (standaard MODE_QC_1).
//
// Gebruik: exec nodemcu_loader.sce; daarna exec dit script.

if ~exists("NODEMCU_ENC") then
    error("Laad eerst de bibliotheek: exec(""<pad>/scilab/nodemcu_xcos/nodemcu_loader.sce"", -1)");
end
here = get_absolute_file_path("example3_positie_encoder.sce");
exec(fullfile(here, "nodemcu_voorbeeld_lib.sci"), -1);

context = [
    "T       = 0.002;     // klokperiode [s]"
    "clk_bit = 0;         // DI-bit van de klokgenerator"
    "clk_bron = 1;       // klokbron: 1 = interne timer, 0 = J11-ingang (klokgenerator J6, dan T = 0.001 met J6 pin 7)"
    "verbinding = 0;     // live verbinding: 0 = USB (bridge), 1 = WiFi-netwerk, 2 = hotspot (zie blok VERBINDING)"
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

// regellus op y = 130: SUM -> PD -> begrenzer -> DAC
[d, kref] = nmv_add(d, nmv_const("ref_pos", 2 * %pi), 80, 100);    // uit y = 120
[d, kenc] = nmv_add(d, enc, 60, 240);                              // uit y = 260
[d, ksum] = nmv_add(d, SUMMATION("define"), 300, 100);             // in 120/140, uit 130
[d, kpd]  = nmv_add(d, nmv_dlr("PDnum", "PDden"), 380, 100);
[d, ksat] = nmv_add(d, nmv_sat(10, -10), 480, 110);
[d, kdac] = nmv_add(d, nmv_dac(0), 600, 110);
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
d = nmv_link(d, [s3, 1], [kdac, 1]);
d = nmv_link(d, [s3, 2], [ko2, 1], [560, 200]);
d = nmv_link(d, [kmux, 1], [ko1, 1]);

d = nmv_clockbus(d, [kclk, 1], list(list(70, [kpd, kdac]), list(220, kenc)));

sb = nmv_superblock(d, "HIL", [2; 1]);
scs_m = nmv_toplevel(sb, list(list(-1, 8, "ref en positie [rad]", 1), ..
                              list(-11, 11, "stuurspanning u [V]", 1)), ..
                     context, 3, "Voorbeeld 3: positieregeling met encoder");

f = fullfile(here, "example3_positie_encoder.zcos");
nmv_finish(scs_m, f);
xcos(f);
