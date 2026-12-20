// nodemcu_test_lib.sci
//
// Hulpfuncties voor de testmodellen in deze map. Bouwt voort op
// ../examples/nodemcu_voorbeeld_lib.sci (nmv_...), die vooraf geladen moet zijn.
//
// Revision: V0.1
// Modified: 15-12-2026

// gemeenschappelijk deel van de context, aangevuld met extra regels
function context = nmt_context(extra)
    context = [
        "T        = 0.002;   // klokperiode [s]"
        "clk_bit  = 0;       // DI-bit van de klokgenerator (alleen bij clk_bron = 0)"
        "clk_bron = 1;       // klokbron: 1 = interne timer, 0 = J11-ingang"
        "verbinding = 0;     // live verbinding: 0 = USB (bridge), 1 = WiFi-netwerk, 2 = hotspot"
        extra
    ];
endfunction

// encoder: tellerstand zonder schaling, teller op 0 bij de start
function blk = nmt_enc(channel)
    blk = NODEMCU_ENC("define");
    blk.graphics.exprs = [string(channel); "1"; "1"];
    blk.model.ipar = [channel; 1];
    blk.model.rpar = 1;
endfunction

// optelling y = u1 + u2 (ook voor vectoren)
function blk = nmt_sum()
    blk = SUMMATION("define");
    blk.graphics.exprs = sci2exp([1; 1]);
    blk.model.ipar = [1; 1];
endfunction

// signaalgenerator met offset en beginfase [graden]; uitdrukkingen als tekst
function blk = nmt_gen(shape, A_expr, f_expr, offset_expr, phase_expr)
    blk = nmv_gen(shape, A_expr, f_expr, 1, 1);
    blk.graphics.exprs(4:5) = [offset_expr; phase_expr];
endfunction

// Kolom blokken (met activatie-ingang, één uitgang) onder elkaar vanaf
// hoogte y, samengevoegd door een multiplexer op x = 220.
// rows: klokbusrijen voor nmv_clockbus.
function [d, kmux, ymid, rows] = nmt_column(d, blks, y)
    n = size(blks);
    ymid = y + 20 + 40 * (n - 1);                   // midden van de kolom
    rows = list();
    ks = [];
    for i = 1:n
        yi = y + 80 * (i - 1);
        [d, k] = nmv_add(d, blks(i), 60, yi);
        ks = [ks, k];
        rows($+1) = list(yi - 20, k);
    end
    mux = nmv_mux(n);
    h = 20 * (n + 1);
    mux.graphics.sz = [10, h];
    [d, kmux] = nmv_add(d, mux, 220, nmv_grid(ymid - h / 2));
    for i = 1:n
        // verste blokken dichtst bij de multiplexer laten knikken: geen kruisingen
        d = nmv_link(d, [ks(i), 1], [kmux, i], 165 + 10 * abs(i - (n + 1) / 2));
    end
endfunction

// Testsignaal voor een uitgangsdevice met n kanalen:
//
//   u = patroon * generatoren + handwaarden
//
// gens = list van generatorblokken; "patroon" is een live parameter (0..1) en
// elk kanaal heeft een live handwaarde met de naam uit names.
// Uitgang [ksum 1] heeft n waarden op hoogte y = 110.
function [d, ksum, rows] = nmt_stimulus(d, gens, names, pmin, pmax)
    n = size(gens);
    [d, kg, yg, rows] = nmt_column(d, gens, 90);
    hand = list();
    for i = 1:n
        hand($+1) = nmv_param(names(i), 0, pmin, pmax, 0);
    end
    [d, kh, yh, rows2] = nmt_column(d, hand, 90 + 80 * n);
    for i = 1:n
        rows($+1) = rows2(i);
    end
    patroon = nmv_param("patroon", 1, 0, 1, 1);
    patroon.graphics.exprs(2) = "patroon_start";
    yg = nmv_pout(d, kg, 1)(2);
    [d, kp] = nmv_add(d, patroon, 270, yg - 20);
    [d, ksum] = nmv_add(d, nmt_sum(), 400, 80);     // in 100/120, uit 110
    d = nmv_link(d, [kg, 1], [kp, 1]);
    d = nmv_link(d, [kp, 1], [ksum, 1], 360);
    d = nmv_link(d, [kh, 1], [ksum, 2], 380);
endfunction

// Zet n bits (0/1) boven elkaar voor de scope: bit k wordt 2k of 2k+1.
// from = [blok poort], uitkomst op superblock-uitgang nout; via: zie nmv_link.
function d = nmt_stack(d, from, n, x, y, nout, via)
    [d, kc] = nmv_add(d, nmv_const(msprintf("2*(0:%d)''", n - 1), 2 * (0:n-1)'), x, y + 50);
    [d, ks] = nmv_add(d, nmt_sum(), x + 100, y);
    [d, ko] = nmv_add(d, nmv_out(nout), x + 200, nmv_pout(d, ks, 1)(2) - 10);
    d = nmv_link(d, from, [ks, 1], via);
    d = nmv_link(d, [kc, 1], [ks, 2]);
    d = nmv_link(d, [ks, 1], [ko, 1]);
endfunction

// streamfrequentie [Hz] in het blok VERBINDING; 115200 baud is genoeg voor
// ongeveer 500 waarden per seconde
function scs_m = nmt_stream(scs_m, hz)
    for i = 1:size(scs_m.objs)
        if typeof(scs_m.objs(i)) == "Block" then
            if scs_m.objs(i).gui == "NODEMCU_COMM" then
                scs_m.objs(i).graphics.exprs(5) = string(hz);
            end
        end
    end
endfunction

// H-brugtest voor type 1 (L298N), 2 (IBT-4) of 3 (IBT-2)
function scs_m = nmt_hbridge_test(typ, bits, title)
    context = nmt_context([
        msprintf("bits     = %s;   // DO-bits van de H-brug", sci2exp(bits))
        "f_pwm    = 1000;    // PWM-frequentie [Hz]"
        "max_duty = 1;       // begrenzing, bijv. 0.5 voor een motor van 6 V op 12 V"
        "f_zwaai  = 0.1;     // frequentie van het heen en weer draaien [Hz]"
        "zwaai_start = 0;    // beginwaarde van zwaai: 0 = motor staat stil bij de start"
    ]);
    [d, kclk] = nmv_inner_new();
    zwaai = nmv_param("zwaai", 0, 0, 1, 1);
    zwaai.graphics.exprs(2) = "zwaai_start";
    brug = nmv_hbridge(typ, bits, "1", 1);
    brug.graphics.exprs(2) = "bits";
    brug.graphics.exprs(4:5) = ["f_pwm"; "max_duty"];

    [d, kgen]  = nmv_add(d, nmt_gen(1, "1", "f_zwaai", "0", "0"), 60, 90);      // uit y = 110
    [d, kzw]   = nmv_add(d, zwaai, 180, 90);
    [d, ksn]   = nmv_add(d, nmv_param("snelheid", 0, -1, 1, 0), 60, 190);       // uit y = 210
    [d, ksum]  = nmv_add(d, nmt_sum(), 320, 90);                                // in 110/130, uit 120
    [d, ksat]  = nmv_add(d, nmv_sat(1, -1), 420, 100);
    [d, kbrug] = nmv_add(d, brug, 540, 100);
    [d, ko]    = nmv_add(d, nmv_out(1), 540, 190);                              // in y = 200
    d = nmv_link(d, [kgen, 1], [kzw, 1]);
    d = nmv_link(d, [kzw, 1], [ksum, 1]);
    d = nmv_link(d, [ksn, 1], [ksum, 2], 280);
    d = nmv_link(d, [ksum, 1], [ksat, 1]);
    [d, s] = nmv_split(d, [ksat, 1], 500, 120);
    d = nmv_link(d, [s, 1], [kbrug, 1]);
    d = nmv_link(d, [s, 2], [ko, 1], [500, 200]);
    d = nmv_clockbus(d, [kclk, 1], list(list(70, [kgen, kbrug]), list(170, ksn)));

    sb = nmv_superblock(d, "HIL", 1);
    scs_m = nmv_toplevel(sb, list(list(-1.1, 1.1, "snelheid (1 = 100 %)", 10)), ..
                         context, 10, title);
endfunction
