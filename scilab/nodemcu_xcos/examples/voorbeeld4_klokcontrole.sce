// voorbeeld4_klokcontrole.sce
//
// Klokcontrole: laat een LED/uitgang knipperen op een vaste frequentie die
// volledig van de klokgenerator afhangt.
//
//   teller 1..2N (één stap per klok-interrupt)
//   DO bit 5 = hoog als teller > N   --> blokgolf met periode 2*N*T
//
//   scope 1: tellerstand
//
// Met T = 1 ms en N = 500 knippert DO bit 5 met 1 Hz. Meet de uitgang met een
// oscilloscoop: wijkt de frequentie af, dan klopt de klokgenerator niet met T
// of worden er interrupts gemist (bekijk dan 's' in de seriële monitor).
//
// Gebruik: exec nodemcu_loader.sce; daarna exec dit script.

if ~exists("NODEMCU_DO") then
    error("Laad eerst de bibliotheek: exec(""<pad>/scilab/nodemcu_xcos/nodemcu_loader.sce"", -1)");
end
here = get_absolute_file_path("voorbeeld4_klokcontrole.sce");
exec(fullfile(here, "nodemcu_voorbeeld_lib.sci"), -1);

context = [
    "T       = 0.001;          // klokperiode [s]"
    "clk_bit = 0;              // DI-bit van de klokgenerator"
    "f_blink = 1;              // gewenste knipperfrequentie [Hz]"
    "N       = round(1/(2*f_blink*T));"
];

[d, kclk] = nmv_inner_new();

cnt = Counter("define");
cnt.graphics.exprs = ["1"; "2*N"; "1"];
cnt.model.ipar = [1; 1000; 1];     // [regel; max; min]
do_ = NODEMCU_DO("define");
do_.graphics.exprs = ["5"; "N"]; do_.model.ipar = 5; do_.model.rpar = 500;

[d, kcnt] = nmv_add(d, cnt, 50, 150);
[d, kdo]  = nmv_add(d, do_, 300, 150);
[d, ko1]  = nmv_add(d, nmv_out(1), 300, 50);

[d, s1] = nmv_split(d, [kcnt, 1], 200, 150);
d = nmv_link(d, [s1, 1], [kdo, 1]);
d = nmv_link(d, [s1, 2], [ko1, 1]);
d = nmv_activate_all(d, [kclk, 1]);

sb = nmv_superblock(d, "HIL", 1);
scs_m = nmv_toplevel(sb, list(list(0, 1100, "tellerstand", 3)), ..
                     context, 3, "Voorbeeld 4: klokcontrole");

f = fullfile(here, "voorbeeld4_klokcontrole.zcos");
nmv_finish(scs_m, f);
xcos(f);
