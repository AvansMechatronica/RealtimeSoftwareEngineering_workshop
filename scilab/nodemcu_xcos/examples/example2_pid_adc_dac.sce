// example2_pid_adc_dac.sce
//
// PID-regelaar: ADC -> regelaar -> DAC, met scopes.
//
//   ref  = ADC kanaal 1 (bijv. potmeter of functiegenerator) + ref_test
//   y    = ADC kanaal 0 (gemeten procesuitgang)
//   u    = PID(ref - y), begrensd op +-10 V  -> DAC kanaal 0
//
//   scope 1: ref en y      scope 2: stuurspanning u
//
// Discrete PID (achterwaartse Euler), als één DLR-blok:
//   C(z) = Kp + Ki*T*z/(z-1) + Kd*(z-1)/(T*z)
//        = [(Kp+Ki*T+Kd/T) z^2 - (Kp+2*Kd/T) z + Kd/T] / (z^2 - z)
//
// Let op: geen anti-windup; houd Ki bescheiden of voeg die zelf toe.
//
// Simulatie op de pc: ADC 0 leest de vorige DAC 0-waarde terug (loopback),
// dus het "proces" is één tijdstap vertraging. ref_test = 2 geeft een
// stapresponsie. Zet ref_test = 0 als de referentie van ADC 1 komt.
//
// Gebruik: exec nodemcu_loader.sce; daarna exec dit script. Opent het diagram in Xcos.

if ~exists("NODEMCU_ADC") then
    error("Laad eerst de bibliotheek: exec(""<pad>/scilab/nodemcu_xcos/nodemcu_loader.sce"", -1)");
end
here = get_absolute_file_path("example2_pid_adc_dac.sce");
exec(fullfile(here, "nodemcu_voorbeeld_lib.sci"), -1);

context = [
    "T        = 0.002;   // klokperiode [s] (500 Hz)"
    "clk_bit  = 0;       // DI-bit van de klokgenerator"
    "clk_bron = 1;       // klokbron: 1 = interne timer, 0 = J11-ingang (klokgenerator J6, dan T = 0.001 met J6 pin 7)"
    "verbinding = 0;     // live verbinding: 0 = USB (bridge), 1 = WiFi-netwerk, 2 = hotspot (zie blok VERBINDING)"
    "Kp       = 0.2;"
    "Ki       = 100;     // [1/s]"
    "Kd       = 0;       // [s]"
    "ref_test = 2;       // [V] testreferentie, 0 op het board als ADC 1 de referentie geeft"
    "// PID als overdrachtsfunctie in z (%z = de variabele z), gebruikt in het DLR-blok"
    "PIDnum = (Kp+Ki*T+Kd/T)*%z^2 - (Kp+2*Kd/T)*%z + Kd/T;"
    "PIDden = %z^2 - %z;"
];

[d, kclk] = nmv_inner_new();

// referentie: ADC 1 + ref_test (boven), meting: ADC 0 (onder)
[d, kref]  = nmv_add(d, nmv_adc(1), 60, 90);                       // uit y = 110
[d, ktst]  = nmv_add(d, nmv_const("ref_test", 2), 70, 150);        // uit y = 170
[d, kradd] = nmv_add(d, BIGSOM_f("define"), 180, 90);              // in 110/130, uit 120
[d, ky]    = nmv_add(d, nmv_adc(0), 60, 240);                      // uit y = 260
// regellus op y = 130: SUM -> PID -> begrenzer -> DAC
[d, ksum]  = nmv_add(d, SUMMATION("define"), 300, 100);            // in 120/140, uit 130
[d, kpid]  = nmv_add(d, nmv_dlr("PIDnum", "PIDden"), 380, 100);
[d, ksat]  = nmv_add(d, nmv_sat(10, -10), 480, 110);
[d, kdac]  = nmv_add(d, nmv_dac(0), 600, 110);
// scope-signalen
mux = nmv_mux(2); mux.graphics.sz = [10, 40];
[d, kmux]  = nmv_add(d, mux, 400, 230);                       // in 240/260, uit 250
[d, ko1]   = nmv_add(d, nmv_out(1), 450, 240);
[d, ko2]   = nmv_add(d, nmv_out(2), 640, 190);

d = nmv_link(d, [kref, 1], [kradd, 1]);
d = nmv_link(d, [ktst, 1], [kradd, 2], 160);
[d, s1] = nmv_split(d, [kradd, 1], 250, 120);
d = nmv_link(d, [s1, 1], [ksum, 1]);
d = nmv_link(d, [s1, 2], [kmux, 1], [250, 240]);
[d, s2] = nmv_split(d, [ky, 1], 280, 260);
d = nmv_link(d, [s2, 1], [ksum, 2], [280, 140]);
d = nmv_link(d, [s2, 2], [kmux, 2]);
d = nmv_link(d, [ksum, 1], [kpid, 1]);
d = nmv_link(d, [kpid, 1], [ksat, 1]);
[d, s3] = nmv_split(d, [ksat, 1], 560, 130);
d = nmv_link(d, [s3, 1], [kdac, 1]);
d = nmv_link(d, [s3, 2], [ko2, 1], [560, 200]);
d = nmv_link(d, [kmux, 1], [ko1, 1]);

d = nmv_clockbus(d, [kclk, 1], list(list(70, [kref, kpid, kdac]), list(220, ky)));

sb = nmv_superblock(d, "HIL", [2; 1]);
scs_m = nmv_toplevel(sb, list(list(-1, 4, "ref en meting y [V]", 0.5), ..
                              list(-11, 11, "stuurspanning u [V]", 0.5)), ..
                     context, 2, "Voorbeeld 2: PID ADC -> DAC");

f = fullfile(here, "example2_pid_adc_dac.zcos");
nmv_finish(scs_m, f);
xcos(f);
