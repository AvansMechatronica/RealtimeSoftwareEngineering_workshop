// maglev_zweefbal.sce
//
// Magnetische zweefbal (maglev) met het RTSW-board: bouwt twee Xcos-diagrammen
// in deze map.
//
//   maglev_hil.zcos        regelaar voor het board (superblock "HIL") met de
//                          NODEMCU-blokken: ADC 0 = H1, ADC 1 = H2, ADC 4 =
//                          spoelstroom (spanning over Rs), DAC 0 = stuurspanning
//                          naar de stroombron (0,0425 A/V).
//   maglev_simulatie.zcos  dezelfde regelaar met een procesmodel (bal, spoel,
//                          hall-sensoren) om op de pc af te stemmen.
//
// Regelaar (discreet, klokperiode T):
//   y = teken * ((H1 - Vq) - kc * (H2 - Vq))      hall-meting, spoelveld eruit
//   r = ref + A_sin * sin(2 pi f_sin t)           setpoint (bal danst op de sinus)
//   e = r - y
//   u = u0 + Kp e + Ki T z/(z-1) e + Kd (1-aD)(z-1)/(T(z-aD)) e,  begrensd 0..10 V
//
// Kp, Ki, Kd, u0 en ref zijn NODEMCU_PARAM-blokken: op het board live in te
// stellen met nodemcu_live() of nodemcu_set("Kp", 90). De beginwaarden staan
// in de context (Simulatie > Context instellen) en gelden voor beide modellen.
//
// Monitors (scopes): 1 setpoint r en meting y, 2 fout e, 3 P-, I- en D-deel,
// 4 stuurspanning u, 5 spoelstroom, 6 ruwe hall-spanningen H1 en H2,
// en in de simulatie 7 de balpositie.
//
// Gebruik:
//   exec("<pad>/scilab/nodemcu_xcos/nodemcu_loader.sce", -1);
//   exec("<pad>/scilab/nodemcu_xcos/maglev/maglev_zweefbal.sce", -1);
// Met mg_open = %f; vooraf worden de diagrammen niet geopend.
//
// LET OP: de procesparameters zijn schattingen. Meet kc (verhouding van het
// spoelveld op H1 en H2, zonder bal) en ref (H1-meting met de bal op de
// gewenste hoogte) op je eigen opstelling en pas ze aan in de context.
//
// Revision: V0.1
// Modified: 17-12-2026

if ~exists("NODEMCU_PARAM") then
    error("Laad eerst de bibliotheek: exec(""<pad>/scilab/nodemcu_xcos/nodemcu_loader.sce"", -1)");
end
mg_here = get_absolute_file_path("maglev_zweefbal.sce");
exec(fullfile(mg_here, "..", "examples", "nodemcu_voorbeeld_lib.sci"), -1);
if ~exists("mg_open") then
    mg_open = %t;
end

// ---------------------------------------------------------------------------
// context
mg_ctx_regelaar = [
    "T        = 0.001;   // klokperiode [s]: 1 kHz, de zweefbal is van zichzelf instabiel"
    "clk_bit  = 0;       // DI-bit van de klokgenerator"
    "clk_bron = 1;       // klokbron: 1 = interne timer, 0 = J11-ingang"
    "verbinding = 0;     // live verbinding: 0 = USB (bridge), 1 = WiFi-netwerk, 2 = hotspot"
    "// --- regelaar (beginwaarden, live te veranderen op het board) ---"
    "Kp       = 80;      // [V/V]"
    "Ki       = 300;     // [V/(V s)]"
    "Kd       = 1.5;     // [V s/V]"
    "u0       = 4.7;     // [V] voorwaartskoppeling: stuurspanning in het werkpunt (0,2 A)"
    "Tf       = 0.002;   // [s] filtertijd van de D-actie"
    "aD       = exp(-T/Tf);"
    "// --- setpoint ---"
    "ref      = 0.2;     // [V] gewenste meting y (H1 met de bal op de zweefhoogte, min Vq)"
    "A_sin    = 0.02;    // [V] amplitude van de sinus op het setpoint (0 = stilstaan; groter dan ~0.03 valt de bal in het model)"
    "f_sin    = 1;       // [Hz]"
    "// --- meting ---"
    "Vq       = 2.5;     // [V] uitgang van de SS49E zonder veld"
    "kc       = 4;       // [-] spoelveld op H1 / spoelveld op H2 (meten zonder bal)"
    "teken    = 1;       // +1 of -1: zo kiezen dat y groter wordt als de bal dichterbij komt"
    "Rs       = 5;       // [ohm] shunt van de stroombron (ADC 4 = Rs * i)"
];
mg_ctx_proces = [
    "// --- procesmodel (alleen simulatie; schattingen) ---"
    "g    = 9.81;        // [m/s2]"
    "m    = 0.012;       // [kg] globe + magneet"
    "x0   = 0.010;       // [m] zweefhoogte: afstand spoel - bovenkant bal"
    "xs   = 0.010;       // [m] lengteschaal van de kracht, F ~ ((x0+xs)/(x+xs))^4"
    "i0   = 0.2;         // [A] spoelstroom in het werkpunt"
    "Fp   = 0.3*m*g;     // [N] aantrekking magneet - ijzerkern zonder stroom, op x0"
    "kf   = (m*g-Fp)/i0; // [N/A] extra kracht per ampere, op x0"
    "kI   = 0.0425;      // [A/V] stroombron"
    "tau  = 0.002;       // [s] tijdconstante van de spoelstroom"
    "Vb   = 0.2;         // [V] veld van de bal op H1 in het werkpunt"
    "xb   = 0.005;       // [m] afstand H1 - magneet bij x = 0"
    "c1   = 1.2;         // [V/A] spoelveld op H1"
    "c2   = 0.3;         // [V/A] spoelveld op H2"
    "xmin = 0.001;       // [m] bal tegen de spoel"
    "xmax = 0.040;       // [m] bal op de bodem"
    "kst  = 2e4;         // [1/s2] stijfheid van de aanslagen"
    "cst  = 100;         // [1/s] demping van de aanslagen"
    "xstart = 0.012;     // [m] beginpositie (bal wordt losgelaten)"
];

// ---------------------------------------------------------------------------
// hulpfuncties
function blk = mg_param(name, pmin, pmax, mode)
    // live parameter met de contextvariabele met dezelfde naam als beginwaarde
    blk = nmv_param(name, 0, pmin, pmax, mode);
    blk.graphics.exprs(2) = name;
endfunction

function blk = mg_bigsom(n, expr)
    blk = BIGSOM_f("define");
    blk.graphics.exprs = expr;
    blk.model.rpar = ones(n, 1);
    blk.graphics.pin = zeros(n, 1);
    blk.graphics.in_implicit = emptystr(n, 1) + "E";
    blk.model.in = -ones(n, 1);
    blk.model.in2 = ones(n, 1);
    blk.model.intyp = ones(n, 1);
    blk.graphics.sz = [40, max(40, 40 * (n - 1))];
endfunction

function blk = mg_in(n)
    blk = IN_f("define");
    blk.model.ipar = n;
    blk.graphics.exprs = string(n);
endfunction

function blk = mg_expr(nin, expr)
    blk = EXPRESSION("define");
    blk.graphics.exprs = [string(nin); expr; "0"];
    blk.graphics.pin = zeros(nin, 1);
    blk.graphics.in_implicit = emptystr(nin, 1) + "E";
    blk.model.in = ones(nin, 1);
    blk.model.in2 = ones(nin, 1);
    blk.model.intyp = ones(nin, 1);
    blk.model.nzcross = 0;
    blk.model.nmode = 0;
    blk.graphics.sz = [60, 40];
endfunction

function blk = mg_int(x0expr)
    blk = INTEGRAL_m("define");
    blk.graphics.exprs(1) = x0expr;
endfunction

// superblock met data-ingangen (insizes), data-uitgangen (outsizes) en een
// activatie-ingang
function sb = mg_superblock(inner, title, insizes, outsizes)
    sb = nmv_superblock(inner, title, outsizes);
    n = size(insizes, "*");
    if n > 0 then
        sb.model.in = insizes(:);
        sb.model.in2 = ones(insizes(:));
        sb.model.intyp = ones(insizes(:));
        sb.graphics.pin = zeros(n, 1);
        sb.graphics.in_implicit = emptystr(n, 1) + "E";
    end
endfunction

// ---------------------------------------------------------------------------
// binnenkant van de superblock. hil = %t: NODEMCU_ADC/DAC; %f: IN_f/OUT_f
// (ingang 1 = H1, 2 = H2, 3 = spanning over Rs; uitgang 4 = u naar het proces)
function d = mg_inner(hil)
    [d, kclk] = nmv_inner_new();

    // ---- ingangen (links) ----
    if hil then
        [d, kh1] = nmv_add(d, nmv_adc(0), 60, 420);    // uit y = 440
        [d, kh2] = nmv_add(d, nmv_adc(1), 60, 500);    // uit y = 520
        [d, kim] = nmv_add(d, nmv_adc(4), 60, 660);    // uit y = 680
    else
        [d, kh1] = nmv_add(d, mg_in(1), 80, 430);
        [d, kh2] = nmv_add(d, mg_in(2), 80, 510);
        [d, kim] = nmv_add(d, mg_in(3), 80, 670);
    end
    [d, kvq] = nmv_add(d, nmv_const("Vq*(1-kc)", 2.5 * (1 - 4)), 60, 580);  // uit y = 600

    // ---- meting y = teken * (H1 - kc H2 - Vq (1 - kc)) ----
    [d, ks1] = nmv_split(d, [kh1, 1], 160, 440);
    [d, ks2] = nmv_split(d, [kh2, 1], 180, 520);
    [d, ksy] = nmv_add(d, mg_bigsom(3, "[1;-kc;-1]"), 260, 440);       // sz 80
    d = nmv_link(d, [ks1, 1], [ksy, 1], 210);
    d = nmv_link(d, [ks2, 1], [ksy, 2], 220);
    d = nmv_link(d, [kvq, 1], [ksy, 3], 230);
    [d, kte] = nmv_add(d, nmv_gain("teken", 1), 360, 460);             // in/uit 480
    d = nmv_link(d, [ksy, 1], [kte, 1]);

    // ---- setpoint r = ref + sinus ----
    [d, kref] = nmv_add(d, mg_param("ref", 0, 2, 0), 60, 80);          // uit y = 100
    [d, kgen] = nmv_add(d, nmv_gen(1, "A_sin", "f_sin", 0.02, 1), 60, 160);
    [d, kr] = nmv_add(d, mg_bigsom(2, "[1;1]"), 260, 80);              // in 100/140? (sz 40)
    d = nmv_link(d, [kref, 1], [kr, 1]);
    d = nmv_link(d, [kgen, 1], [kr, 2], 200);

    // ---- fout e = r - y ----
    [d, sr] = nmv_split(d, [kr, 1], 330, 100);
    [d, sy] = nmv_split(d, [kte, 1], 430, 480);
    [d, ke] = nmv_add(d, SUMMATION("define"), 460, 200);               // in 220/240, uit 230
    d = nmv_link(d, [sr, 1], [ke, 1], 400);
    d = nmv_link(d, [sy, 1], [ke, 2], 440);

    // ---- PID: P (y 230), I (y 310), D (y 390); u0 bovenaan ----
    [d, se1] = nmv_split(d, [ke, 1], 540, 230);
    [d, kkp] = nmv_add(d, mg_param("Kp", 0, 300, 1), 640, 210);        // in/uit 230
    d = nmv_link(d, [se1, 1], [kkp, 1]);
    [d, se2] = nmv_split(d, [se1, 2], 560, 310, [540, 310]);
    [d, kint] = nmv_add(d, nmv_dlr("T*z", "z-1"), 580, 290);           // in/uit 310
    [d, kki] = nmv_add(d, mg_param("Ki", 0, 2000, 1), 680, 290);
    d = nmv_link(d, [se2, 1], [kint, 1]);
    d = nmv_link(d, [kint, 1], [kki, 1]);
    [d, kder] = nmv_add(d, nmv_dlr("(1-aD)*(z-1)", "T*(z-aD)"), 580, 370); // in/uit 390
    [d, kkd] = nmv_add(d, mg_param("Kd", 0, 5, 1), 680, 370);
    d = nmv_link(d, [se2, 2], [kder, 1], [560, 390]);
    d = nmv_link(d, [kder, 1], [kkd, 1]);
    [d, ku0] = nmv_add(d, mg_param("u0", 0, 10, 0), 680, 130);         // uit y = 150

    [d, sp] = nmv_split(d, [kkp, 1], 760, 230);
    [d, si] = nmv_split(d, [kki, 1], 770, 310);
    [d, sd] = nmv_split(d, [kkd, 1], 780, 390);
    [d, ksu] = nmv_add(d, mg_bigsom(4, "[1;1;1;1]"), 820, 120);        // sz 120: in 150/180/210/240
    d = nmv_link(d, [ku0, 1], [ksu, 1]);
    d = nmv_link(d, [sp, 1], [ksu, 2], 790);
    d = nmv_link(d, [si, 1], [ksu, 3], 800);
    d = nmv_link(d, [sd, 1], [ksu, 4], 810);
    [d, ksat] = nmv_add(d, nmv_sat(10, 0), 900, 160);                  // in/uit 180
    d = nmv_link(d, [ksu, 1], [ksat, 1]);
    [d, su] = nmv_split(d, [ksat, 1], 980, 180);
    if hil then
        [d, kdac] = nmv_add(d, nmv_dac(0), 1040, 160);
        d = nmv_link(d, [su, 1], [kdac, 1]);
    end

    // ---- monitors (uitgangen van de superblock) ----
    // 1: r en y
    mux = nmv_mux(2); mux.graphics.sz = [10, 40];
    [d, km1] = nmv_add(d, mux, 1040, 540);                             // in 550/570
    d = nmv_link(d, [sr, 2], [km1, 1], [330, 550]);
    d = nmv_link(d, [sy, 2], [km1, 2], [430, 570]);
    [d, ko1] = nmv_add(d, nmv_out(1), 1090, 550);
    d = nmv_link(d, [km1, 1], [ko1, 1]);
    // 2: e
    [d, ko2] = nmv_add(d, nmv_out(2), 1090, 600);
    [d, se3] = nmv_split(d, [se2, 3], 560, 610, [560, 610]);
    d = nmv_link(d, [se3, 1], [ko2, 1]);
    // 3: P, I, D
    mux3 = nmv_mux(3); mux3.graphics.sz = [10, 60];
    [d, km3] = nmv_add(d, mux3, 1040, 650);
    d = nmv_link(d, [sp, 2], [km3, 1], 760);
    d = nmv_link(d, [si, 2], [km3, 2], 770);
    d = nmv_link(d, [sd, 2], [km3, 3], 780);
    [d, ko3] = nmv_add(d, nmv_out(3), 1090, 670);
    d = nmv_link(d, [km3, 1], [ko3, 1]);
    // 4: u
    [d, ko4] = nmv_add(d, nmv_out(4), 1090, 250);
    d = nmv_link(d, [su, 2], [ko4, 1], 980);
    // 5: spoelstroom i = U_Rs / Rs
    [d, kgi] = nmv_add(d, nmv_gain("1/Rs", 0.2), 360, 660);            // in/uit 680
    d = nmv_link(d, [kim, 1], [kgi, 1]);
    [d, ko5] = nmv_add(d, nmv_out(5), 1090, 770);
    d = nmv_link(d, [kgi, 1], [ko5, 1], 1000);
    // 6: H1 en H2
    mux6 = nmv_mux(2); mux6.graphics.sz = [10, 40];
    [d, km6] = nmv_add(d, mux6, 1040, 830);
    d = nmv_link(d, [ks1, 2], [km6, 1], [160, 840]);
    d = nmv_link(d, [ks2, 2], [km6, 2], [180, 860]);
    [d, ko6] = nmv_add(d, nmv_out(6), 1090, 840);
    d = nmv_link(d, [km6, 1], [ko6, 1]);

    // klokbus: een rij per hoogte, zodat geen activatielijn door een blok loopt
    top = [kref, ku0];
    if hil then
        top = [top, kdac];
    end
    rows = list(list(50, top), list(145, kgen), list(275, kint), list(362, kder));
    if hil then
        rows($+1) = list(405, kh1);
        rows($+1) = list(485, kh2);
        rows($+1) = list(645, kim);
    end
    d = nmv_clockbus(d, [kclk, 1], rows);
endfunction

mg_scopes = list(list(-0.1, 0.5, "1 setpoint r en meting y [V]", 2), ..
                 list(-0.2, 0.2, "2 fout e [V]", 2), ..
                 list(-6, 6, "3 P-, I- en D-deel [V]", 2), ..
                 list(-1, 11, "4 stuurspanning u (DAC 0) [V]", 2), ..
                 list(-0.05, 0.5, "5 spoelstroom [A]", 2), ..
                 list(0, 5, "6 hall-sensoren H1, H2 [V]", 2));
mg_outs = [2; 1; 3; 1; 1; 2];

// ---------------------------------------------------------------------------
// 1. HIL-model voor het board
sb = nmv_superblock(mg_inner(%t), "HIL", mg_outs);
scs_m = nmv_toplevel(sb, mg_scopes, mg_ctx_regelaar, 30, "Magnetische zweefbal: HIL-regelaar");
mg_f_hil = fullfile(mg_here, "maglev_hil.zcos");
nmv_finish(scs_m, mg_f_hil);
scs_m_hil = scs_m;

// ---------------------------------------------------------------------------
// 2. simulatiemodel: zelfde regelaar met procesmodel
sb = mg_superblock(mg_inner(%f), "HIL", [1; 1; 1], mg_outs);
scs_m = nmv_toplevel(sb, mg_scopes, [mg_ctx_regelaar; mg_ctx_proces], 5, ..
                     "Magnetische zweefbal: simulatie met procesmodel");
// de superblock en de scope voor u vinden
for k = 1:size(scs_m.objs)
    o = scs_m.objs(k);
    if typeof(o) == "Block" then
        if o.gui == "SUPER_f" then ksb = k; end
    end
end
// link superblock-uitgang 4 -> scope 4 opzoeken en vervangen door een splitsing
for k = 1:size(scs_m.objs)
    o = scs_m.objs(k);
    if typeof(o) == "Link" then
        if o.from(1) == ksb & o.from(2) == 4 then kl4 = k; kscope4 = o.to(1); end
    end
end
scs_m.objs(kl4) = mlist("Deleted");
p4 = nmv_pout(scs_m, ksb, 4);
[scs_m, sU] = nmv_split(scs_m, [ksb, 4], p4(1) + 40, p4(2));
scs_m = nmv_link(scs_m, [sU, 1], [kscope4, 1]);

y0 = 700;   // procesmodel onder de rest
[scs_m, kcl] = nmv_add(scs_m, CLR("define"), 60, y0);
scs_m.objs(kcl).graphics.exprs = ["kI"; "tau*s+1"];
scs_m = nmv_link(scs_m, [sU, 2], [kcl, 1], [p4(1) + 40, y0 - 40; 20, y0 - 40; 20, y0 + 20]);
[scs_m, sI] = nmv_split(scs_m, [kcl, 1], 140, y0 + 20);
acc = "g-(Fp+kf*u1)/m*((x0+xs)/(u2+xs))^4+(u2<xmin)*(kst*(xmin-u2)-cst*u3)+(u2>xmax)*(kst*(xmax-u2)-cst*u3)";
[scs_m, ka] = nmv_add(scs_m, mg_expr(3, acc), 200, y0);              // in 10,20,30 van 40? zie pin
[scs_m, kv] = nmv_add(scs_m, mg_int("0"), 300, y0);
[scs_m, kx] = nmv_add(scs_m, mg_int("xstart"), 400, y0);
scs_m = nmv_link(scs_m, [sI, 1], [ka, 1]);
scs_m = nmv_link(scs_m, [ka, 1], [kv, 1]);
[scs_m, sv] = nmv_split(scs_m, [kv, 1], 370, y0 + 20);
scs_m = nmv_link(scs_m, [sv, 1], [kx, 1]);
scs_m = nmv_link(scs_m, [sv, 2], [ka, 3], [370, y0 + 80; 180, y0 + 80; 180, y0 + 30]);
[scs_m, sx] = nmv_split(scs_m, [kx, 1], 480, y0 + 20);
[scs_m, sx2] = nmv_split(scs_m, [sx, 1], 500, y0 + 20);
scs_m = nmv_link(scs_m, [sx, 2], [ka, 2], [480, y0 + 100; 170, y0 + 100; 170, y0 + 20]);
// sensoren
[scs_m, kh1] = nmv_add(scs_m, mg_expr(2, "Vq+Vb*((x0+xb)/(u1+xb))^3+c1*u2"), 560, y0);
[scs_m, kh2] = nmv_add(scs_m, mg_expr(1, "Vq+c2*u1"), 560, y0 + 140);
[scs_m, kur] = nmv_add(scs_m, nmv_gain("Rs", 5), 560, y0 + 220);
scs_m = nmv_link(scs_m, [sx2, 1], [kh1, 1]);
[scs_m, sI2] = nmv_split(scs_m, [sI, 2], 140, y0 + 160, [140, y0 + 160]);
[scs_m, sI3] = nmv_split(scs_m, [sI2, 1], 150, y0 + 160);
scs_m = nmv_link(scs_m, [sI3, 1], [kh1, 2], [540, y0 + 160; 540, y0 + 30]);
scs_m = nmv_link(scs_m, [sI3, 2], [kh2, 1], [150, y0 + 160; 150, y0 + 160]);
scs_m = nmv_link(scs_m, [sI2, 2], [kur, 1], [140, y0 + 240]);
// naar de superblock-ingangen (links van de superblock)
for j = 1:3
    pj = nmv_pin(scs_m, ksb, j);
    src = list(kh1, kh2, kur);
    ps = nmv_pout(scs_m, src(j), 1);
    xr = 680 + 20 * j;
    yb = y0 + 380 + 20 * j;
    scs_m = nmv_link(scs_m, [src(j), 1], [ksb, j], [xr, ps(2); xr, yb; -20 - 10 * j, yb; -20 - 10 * j, pj(2)]);
end
// scope 7: positie in mm
[scs_m, kmm] = nmv_add(scs_m, nmv_gain("1000", 1000), 600, y0 + 300);
scs_m = nmv_link(scs_m, [sx2, 2], [kmm, 1], [500, y0 + 320]);
[scs_m, ksc7] = nmv_add(scs_m, nmv_scope(0, 40, 2, 7, "7 balpositie x [mm] (0 = tegen de spoel)"), 800, y0 + 300);
scs_m = nmv_link(scs_m, [kmm, 1], [ksc7, 1]);
// scope 7 met een eigen klok (periode T)
[scs_m, kc7] = nmv_add(scs_m, SampleCLK("define"), 800, y0 + 220);
scs_m.objs(kc7).graphics.exprs = ["T"; "0"];
scs_m.objs(kc7).model.rpar = [0.001; 0];
scs_m = nmv_evlink(scs_m, [kc7, 1], ksc7);

mg_f_sim = fullfile(mg_here, "maglev_simulatie.zcos");
nmv_finish(scs_m, mg_f_sim);
scs_m_sim = scs_m;

if mg_open then
    xcos(mg_f_hil);
    xcos(mg_f_sim);
end
