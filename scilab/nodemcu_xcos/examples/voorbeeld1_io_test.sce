// voorbeeld1_io_test.sce
//
// I/O-test: controleer de bedrading en de timing van het board.
//
//   ADC kanaal 0 en 1  --> versterking K --> DAC kanaal 0 en 1
//   DI bit 1, 2, 3     --> DO bit 2, 3, 4
//
//   scope 1: ADC 0 en 1     scope 2: DI 1..3
//
// Op het board: zet een spanning (functiegenerator) op ADC 0/1 en meet de DAC
// met een oscilloscoop; de vertraging is maximaal één klokperiode.
// DO bit 0 en 1 (ESCON enable/power-on) worden bewust NIET gebruikt.
//
// Gebruik: exec nodemcu_loader.sce; daarna exec dit script.

if ~exists("NODEMCU_ADC") then
    error("Laad eerst de bibliotheek: exec(""<pad>/scilab/nodemcu_xcos/nodemcu_loader.sce"", -1)");
end
here = get_absolute_file_path("voorbeeld1_io_test.sce");
exec(fullfile(here, "nodemcu_voorbeeld_lib.sci"), -1);

context = [
    "T       = 0.001;   // klokperiode [s]"
    "clk_bit = 0;       // DI-bit van de klokgenerator"
    "K       = 1;       // versterking ADC -> DAC"
];

[d, kclk] = nmv_inner_new();

adc = NODEMCU_ADC("define"); adc.graphics.exprs = "[0 1]"; adc.model.ipar = [0; 1]; adc.model.out = 2;
dac = NODEMCU_DAC("define"); dac.graphics.exprs = "[0 1]"; dac.model.ipar = [0; 1]; dac.model.in  = 2;
di  = NODEMCU_DI("define");  di.graphics.exprs  = "[1 2 3]"; di.model.ipar = [1; 2; 3]; di.model.out = 3;
do_ = NODEMCU_DO("define");  do_.graphics.exprs = ["[2 3 4]"; "0.5"]; do_.model.ipar = [2; 3; 4]; do_.model.in = 3;

[d, kadc] = nmv_add(d, adc, 50, 200);
[d, kk]   = nmv_add(d, nmv_gain("K", 1), 250, 200);
[d, kdac] = nmv_add(d, dac, 400, 200);
[d, kdi]  = nmv_add(d, di, 50, 50);
[d, kdo]  = nmv_add(d, do_, 400, 50);
[d, ko1]  = nmv_add(d, nmv_out(1), 400, 280);
[d, ko2]  = nmv_add(d, nmv_out(2), 400, -30);

[d, s1] = nmv_split(d, [kadc, 1], 170, 200);
d = nmv_link(d, [s1, 1], [kk, 1]);
d = nmv_link(d, [s1, 2], [ko1, 1]);
d = nmv_link(d, [kk, 1], [kdac, 1]);
[d, s2] = nmv_split(d, [kdi, 1], 170, 50);
d = nmv_link(d, [s2, 1], [kdo, 1]);
d = nmv_link(d, [s2, 2], [ko2, 1]);
d = nmv_activate_all(d, [kclk, 1]);

sb = nmv_superblock(d, "HIL", [2; 3]);
scs_m = nmv_toplevel(sb, list(list(-11, 11, "ADC 0 en 1 [V]", 0.1), ..
                              list(-0.5, 1.5, "DI bit 1..3", 0.1)), ..
                     context, 1, "Voorbeeld 1: I/O-test");

f = fullfile(here, "voorbeeld1_io_test.zcos");
nmv_finish(scs_m, f);
xcos(f);
