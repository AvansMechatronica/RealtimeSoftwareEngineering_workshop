// voorbeeld2_pid_adc_dac.sce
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
here = get_absolute_file_path("voorbeeld2_pid_adc_dac.sce");
exec(fullfile(here, "nodemcu_voorbeeld_lib.sci"), -1);

context = [
    "T        = 0.001;   // klokperiode [s] (= klokgenerator)"
    "clk_bit  = 0;       // DI-bit van de klokgenerator"
    "Kp       = 0.2;"
    "Ki       = 100;     // [1/s]"
    "Kd       = 0;       // [s]"
    "ref_test = 2;       // [V] testreferentie, 0 op het board als ADC 1 de referentie geeft"
];

[d, kclk] = nmv_inner_new();

adc_ref = NODEMCU_ADC("define"); adc_ref.graphics.exprs = "1"; adc_ref.model.ipar = 1;
adc_y   = NODEMCU_ADC("define"); adc_y.graphics.exprs   = "0"; adc_y.model.ipar   = 0;
dac     = NODEMCU_DAC("define"); dac.graphics.exprs     = "0"; dac.model.ipar     = 0;

[d, kref]  = nmv_add(d, adc_ref, 50, 200);
[d, ktst]  = nmv_add(d, nmv_const("ref_test", 2), 50, 260);
[d, kradd] = nmv_add(d, BIGSOM_f("define"), 150, 220);      // ref = ADC1 + ref_test
[d, ky]    = nmv_add(d, adc_y, 50, 100);
[d, ksum]  = nmv_add(d, SUMMATION("define"), 300, 150);     // e = ref - y
[d, kpid]  = nmv_add(d, nmv_dlr("(Kp+Ki*T+Kd/T)*z^2-(Kp+2*Kd/T)*z+Kd/T", "z^2-z"), 400, 150);
[d, ksat]  = nmv_add(d, nmv_sat(10, -10), 500, 150);
[d, kdac]  = nmv_add(d, dac, 650, 150);
[d, kmux]  = nmv_add(d, nmv_mux(2), 450, 300);
[d, ko1]   = nmv_add(d, nmv_out(1), 550, 300);
[d, ko2]   = nmv_add(d, nmv_out(2), 650, 50);

d = nmv_link(d, [kref, 1], [kradd, 1]);
d = nmv_link(d, [ktst, 1], [kradd, 2]);
[d, s1] = nmv_split(d, [kradd, 1], 250, 220);
d = nmv_link(d, [s1, 1], [ksum, 1]);
d = nmv_link(d, [s1, 2], [kmux, 1]);
[d, s2] = nmv_split(d, [ky, 1], 250, 100);
d = nmv_link(d, [s2, 1], [ksum, 2]);
d = nmv_link(d, [s2, 2], [kmux, 2]);
d = nmv_link(d, [ksum, 1], [kpid, 1]);
d = nmv_link(d, [kpid, 1], [ksat, 1]);
[d, s3] = nmv_split(d, [ksat, 1], 600, 150);
d = nmv_link(d, [s3, 1], [kdac, 1]);
d = nmv_link(d, [s3, 2], [ko2, 1]);
d = nmv_link(d, [kmux, 1], [ko1, 1]);
d = nmv_activate_all(d, [kclk, 1]);

sb = nmv_superblock(d, "HIL", [2; 1]);
scs_m = nmv_toplevel(sb, list(list(-1, 4, "ref en meting y [V]", 0.5), ..
                              list(-11, 11, "stuurspanning u [V]", 0.5)), ..
                     context, 2, "Voorbeeld 2: PID ADC -> DAC");

f = fullfile(here, "voorbeeld2_pid_adc_dac.zcos");
nmv_finish(scs_m, f);
xcos(f);
