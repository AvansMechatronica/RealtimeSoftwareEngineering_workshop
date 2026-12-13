// example7_pid_live.sce
//
// PID-regelaar met LIVE instelbare Kp, Ki en Kd.
//
// Zelfde regellus als voorbeeld 2 (ref = ADC 1 + ref_test, meting = ADC 0,
// stuurspanning -> DAC 0), maar de PID is opgebouwd uit losse P-, I- en
// D-takken, met de versterkingen als NODEMCU_PARAM-blokken:
//
//   u = Kp*e + Ki * I(e) + Kd * D(e)
//   I(z) = T z/(z-1)    (integrator, achterwaartse Euler)
//   D(z) = (z-1)/(T z)  (differentiator)
//
// Op het board verander je Kp, Ki en Kd terwijl het draait:
//   1. start tools/nodemcu_bridge.py
//   2. in Scilab: nodemcu_live()  -> schuifregelaars + live grafieken
//      of: nodemcu_set("Kp", 0.5)
// De waarden worden op het board begrensd (Kp 0..5, Ki 0..500, Kd 0..0.01).
// In de simulatie op de pc gelden de beginwaarden (zelfde gedrag als
// voorbeeld 2).
//
// Gebruik: exec nodemcu_loader.sce; daarna exec dit script.

if ~exists("NODEMCU_PARAM") then
    error("Laad eerst de bibliotheek: exec(""<pad>/scilab/nodemcu_xcos/nodemcu_loader.sce"", -1)");
end
here = get_absolute_file_path("example7_pid_live.sce");
exec(fullfile(here, "nodemcu_voorbeeld_lib.sci"), -1);

context = [
    "T        = 0.002;   // klokperiode [s]"
    "clk_bit  = 0;       // DI-bit van de klokgenerator"
    "clk_bron = 1;       // klokbron: 1 = interne timer, 0 = J11-ingang (klokgenerator J6, dan T = 0.001 met J6 pin 7)"
    "verbinding = 0;     // live verbinding: 0 = USB (bridge), 1 = WiFi-netwerk, 2 = hotspot (zie blok VERBINDING)"
    "ref_test = 2;       // [V] testreferentie, 0 op het board als ADC 1 de referentie geeft"
];

[d, kclk] = nmv_inner_new();

// referentie en foutsignaal (zelfde opbouw als voorbeeld 2)
[d, kref]  = nmv_add(d, nmv_adc(1), 60, 90);                       // uit y = 110
[d, ktst]  = nmv_add(d, nmv_const("ref_test", 2), 70, 150);        // uit y = 170
[d, kradd] = nmv_add(d, BIGSOM_f("define"), 180, 90);              // in 110/130, uit 120
[d, ksum]  = nmv_add(d, SUMMATION("define"), 300, 100);            // in 120/140, uit 130 (= e)
[d, ky]    = nmv_add(d, nmv_adc(0), 60, 360);                      // uit y = 380

// drie takken: I (y = 130), D (y = 200), P (y = 270)
[d, kint]  = nmv_add(d, nmv_dlr("T*z", "z-1"), 390, 100);          // in/uit 130
[d, kki]   = nmv_add(d, nmv_param("Ki", 100, 0, 500, 1), 570, 110);
[d, kkd]   = nmv_add(d, nmv_param("Kd", 0, 0, 0.01, 1), 390, 180); // in/uit 200
[d, kder]  = nmv_add(d, nmv_dlr("z-1", "T*z"), 480, 170);
[d, kkp]   = nmv_add(d, nmv_param("Kp", 0.2, 0, 5, 1), 390, 250);  // in/uit 270
som3 = BIGSOM_f("define");
som3.graphics.exprs = "[1;1;1]";
som3.model.rpar = [1; 1; 1];
som3.graphics.pin = [0; 0; 0];
som3.graphics.in_implicit = ["E"; "E"; "E"];
som3.model.in = [-1; -1; -1];
som3.model.in2 = [1; 1; 1];
som3.model.intyp = [1; 1; 1];
som3.graphics.sz = [40, 280];
[d, ksom] = nmv_add(d, som3, 680, 60);                             // in 130/200/270, uit 200

[d, ksat]  = nmv_add(d, nmv_sat(10, -10), 760, 180);               // in/uit 200
[d, kdac]  = nmv_add(d, nmv_dac(0), 870, 180);
// scope-signalen
mux = nmv_mux(2); mux.graphics.sz = [10, 40];
[d, kmux]  = nmv_add(d, mux, 400, 353.3333);                       // in 366.7/380
[d, ko1]   = nmv_add(d, nmv_out(1), 450, 363.3333);
[d, ko2]   = nmv_add(d, nmv_out(2), 890, 250);                     // in y = 260

d = nmv_link(d, [kref, 1], [kradd, 1]);
d = nmv_link(d, [ktst, 1], [kradd, 2], 160);
[d, s1] = nmv_split(d, [kradd, 1], 250, 120);
d = nmv_link(d, [s1, 1], [ksum, 1]);
d = nmv_link(d, [s1, 2], [kmux, 1], [250, 366.6667]);
[d, s2] = nmv_split(d, [ky, 1], 280, 380);
d = nmv_link(d, [s2, 1], [ksum, 2], [280, 140]);
d = nmv_link(d, [s2, 2], [kmux, 2]);

[d, se1] = nmv_split(d, [ksum, 1], 360, 130);
d = nmv_link(d, [se1, 1], [kint, 1]);
d = nmv_link(d, [kint, 1], [kki, 1]);
d = nmv_link(d, [kki, 1], [ksom, 1]);
[d, se2] = nmv_split(d, [se1, 2], 360, 200, [360, 200]);
d = nmv_link(d, [se2, 1], [kkd, 1]);
d = nmv_link(d, [kkd, 1], [kder, 1]);
d = nmv_link(d, [kder, 1], [ksom, 2]);
d = nmv_link(d, [se2, 2], [kkp, 1], [360, 270]);
d = nmv_link(d, [kkp, 1], [ksom, 3]);

d = nmv_link(d, [ksom, 1], [ksat, 1]);
[d, s3] = nmv_split(d, [ksat, 1], 830, 200);
d = nmv_link(d, [s3, 1], [kdac, 1]);
d = nmv_link(d, [s3, 2], [ko2, 1], [830, 260]);
d = nmv_link(d, [kmux, 1], [ko1, 1]);

d = nmv_clockbus(d, [kclk, 1], list(list(50, [kref, kint, kder, kdac]), list(345, ky)));

sb = nmv_superblock(d, "HIL", [2; 1]);
scs_m = nmv_toplevel(sb, list(list(-1, 4, "ref en meting y [V]", 0.5), ..
                              list(-11, 11, "stuurspanning u [V]", 0.5)), ..
                     context, 2, "Voorbeeld 7: PID met live parameters");

f = fullfile(here, "example7_pid_live.zcos");
nmv_finish(scs_m, f);
xcos(f);
