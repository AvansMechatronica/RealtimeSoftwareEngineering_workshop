// example4_klokcontrole.sce
//
// Klokcontrole: laat een LED/uitgang knipperen op een vaste frequentie die
// volledig van de klokgenerator afhangt.
//
//   teller 1..2N (één stap per klok-interrupt)
//   DO bit 5 = hoog als teller > N   --> blokgolf met periode 2*N*T
//
//   scope 1: tellerstand
//
// Met T = 2 ms en N = 250 knippert DO bit 5 met 1 Hz. Meet de uitgang met een
// oscilloscoop: wijkt de frequentie af, dan klopt de klokgenerator niet met T
// of worden er interrupts gemist (bekijk dan 's' in de seriële monitor).
//
// Gebruik: exec nodemcu_loader.sce; daarna exec dit script.

if ~exists("NODEMCU_DO") then
    error("Laad eerst de bibliotheek: exec(""<pad>/scilab/nodemcu_xcos/nodemcu_loader.sce"", -1)");
end
here = get_absolute_file_path("example4_klokcontrole.sce");
exec(fullfile(here, "nodemcu_voorbeeld_lib.sci"), -1);

context = [
    "T       = 0.002;          // klokperiode [s]"
    "clk_bit = 0;              // DI-bit van de klokgenerator"
    "clk_bron = 1;       // klokbron: 1 = interne timer, 0 = J11-ingang (klokgenerator J6, dan T = 0.001 met J6 pin 7)"
    "verbinding = 0;     // live verbinding: 0 = USB (bridge), 1 = WiFi-netwerk, 2 = hotspot (zie blok VERBINDING)"
    "f_blink = 1;              // gewenste knipperfrequentie [Hz]"
    "N       = round(1/(2*f_blink*T));"
];

[d, kclk] = nmv_inner_new();

cnt = Counter("define");
cnt.graphics.exprs = ["1"; "2*N"; "1"];
cnt.model.ipar = [1; 1000; 1];     // [regel; max; min]

[d, kcnt] = nmv_add(d, cnt, 60, 90);                               // uit y = 110
[d, kdo]  = nmv_add(d, nmv_do(5, "N", 500), 260, 90);
[d, ko1]  = nmv_add(d, nmv_out(1), 260, 160);                      // in y = 170

[d, s1] = nmv_split(d, [kcnt, 1], 190, 110);
d = nmv_link(d, [s1, 1], [kdo, 1]);
d = nmv_link(d, [s1, 2], [ko1, 1], [190, 170]);

d = nmv_clockbus(d, [kclk, 1], list(list(70, [kcnt, kdo])));

sb = nmv_superblock(d, "HIL", 1);
scs_m = nmv_toplevel(sb, list(list(0, 1100, "tellerstand", 3)), ..
                     context, 3, "Voorbeeld 4: klokcontrole");

f = fullfile(here, "example4_klokcontrole.zcos");
nmv_finish(scs_m, f);
xcos(f);
