// nodemcu_voorbeeld_lib.sci
//
// Hulpfuncties om de voorbeelddiagrammen via een script op te bouwen, met een
// nette opmaak: blokken op vaste posities, haakse verbindingen en een
// "klokbus" voor de activaties.
//
// Opbouw van elk voorbeeld:
//
//   hoogste niveau:  NODEMCU_CLK --klokbus--> superblock "HIL" en scopes
//                    superblock-uitgangen -----> scopes (CSCOPE)
//
//   in de superblock: CLKINV_f (activatie-ingang) --klokbus--> alle blokken
//                    met een activatie-ingang; OUT_f-poorten voor de signalen
//                    die je op de scopes wilt zien.
//
// Coördinaten zijn die van Xcos: x naar rechts, y naar BENEDEN, in pixels.
// (x, y) bij nmv_add is de linkerbovenhoek van het blok.
//
// Revision: V0.3
// Modified: 13-12-2026

// ---------------------------------------------------------------------------
// blok toevoegen met linkerbovenhoek (x, y); geeft index terug.
// Blokgroottes uit "define" zijn in rastereenheden; Xcos rekent met pixels,
// dus die worden met 20 vermenigvuldigd (zoals het palet dat ook doet).
function [d, k] = nmv_add(d, blk, x, y)
    if max(blk.graphics.sz) < 5 then
        blk.graphics.sz = blk.graphics.sz * 20;
    end
    blk.graphics.orig = [x, y];
    d.objs($+1) = blk;
    k = size(d.objs);
endfunction

// split-blok met middelpunt (x, y)
function [d, k] = nmv_add_split(d, blk, x, y)
    blk.graphics.sz = [7, 7];
    [d, k] = nmv_add(d, blk, x - 3.5, y - 3.5);
endfunction

// ---------------------------------------------------------------------------
// positie van poorten. Xcos verdeelt de poorten gelijkmatig over de zijkant
// en rondt de afstand tot de hoek af op het raster (10 pixels), zie
// BlockPositioning.calculateAlignedPosition in Xcos. Zonder die afronding
// komen de lijnen een paar pixels naast de poort uit en worden ze schuin.

function v = nmv_grid(v)
    // afronden op 10, bij precies .5 naar even (zoals Math.IEEEremainder)
    q = v / 10;
    r = round(q);
    if abs(abs(q - fix(q)) - 0.5) < 1e-9 then
        r = 2 * round(q / 2);
    end
    v = 10 * r;
endfunction

function p = nmv_pin(d, k, i)
    g = d.objs(k).graphics;
    if or(d.objs(k).gui == ["SPLIT_f", "CLKSPLIT_f"]) then
        p = g.orig + g.sz / 2;
        return
    end
    n = size(d.objs(k).model.in, "*");
    p = [g.orig(1), g.orig(2) + nmv_grid(g.sz(2) * i / (n + 1))];
endfunction

function p = nmv_pout(d, k, i)
    g = d.objs(k).graphics;
    if or(d.objs(k).gui == ["SPLIT_f", "CLKSPLIT_f"]) then
        p = g.orig + g.sz / 2;
        return
    end
    n = size(d.objs(k).model.out, "*");
    p = [g.orig(1) + g.sz(1), g.orig(2) + nmv_grid(g.sz(2) * i / (n + 1))];
endfunction

function p = nmv_pein(d, k)
    g = d.objs(k).graphics;
    if d.objs(k).gui == "CLKSPLIT_f" then
        p = g.orig + g.sz / 2;
        return
    end
    p = [g.orig(1) + nmv_grid(g.sz(1) / 2), g.orig(2)];
endfunction

function p = nmv_peout(d, k, i)
    g = d.objs(k).graphics;
    if d.objs(k).gui == "CLKSPLIT_f" then
        p = g.orig + g.sz / 2;
        return
    end
    n = size(d.objs(k).model.evtout, "*");
    p = [g.orig(1) + nmv_grid(g.sz(1) * i / (n + 1)), g.orig(2) + g.sz(2)];
endfunction

// ---------------------------------------------------------------------------
// datalink van [blok poort] naar [blok poort], haaks.
// via = []          : recht als beide poorten even hoog liggen, anders een
//                     knik halverwege
// via = x (scalair) : verticale knik op x
// via = [x1 y1; ...]: eigen tussenpunten
function d = nmv_link(d, from, to, via)
    if ~exists("via", "local") then
        via = [];
    end
    a = nmv_pout(d, from(1), from(2));
    b = nmv_pin(d, to(1), to(2));
    pts = nmv_route_h(a, b, via);
    d.objs($+1) = scicos_link(xx=pts(:, 1), yy=pts(:, 2), ct=[1, 1], ..
                              from=[from(1), from(2), 0], to=[to(1), to(2), 1]);
endfunction

// activatielink van [blok poort] naar blok k (activatie-ingang 1), haaks:
// eerst horizontaal, dan verticaal (of eigen tussenpunten via)
function d = nmv_evlink(d, from, k, via)
    if ~exists("via", "local") then
        via = [];
    end
    a = nmv_peout(d, from(1), from(2));
    b = nmv_pein(d, k);
    if via == [] then
        if abs(a(1) - b(1)) < 0.5 | abs(a(2) - b(2)) < 0.5 then
            pts = [a; b];
        else
            pts = [a; b(1), a(2); b];
        end
    else
        pts = [a; via; b];
    end
    d.objs($+1) = scicos_link(xx=pts(:, 1), yy=pts(:, 2), ct=[5, -1], ..
                              from=[from(1), from(2), 0], to=[k, 1, 1]);
endfunction

function pts = nmv_route_h(a, b, via)
    if size(via, "*") == 0 then
        if abs(a(2) - b(2)) < 0.5 then
            pts = [a; b];
        else
            xm = (a(1) + b(1)) / 2;
            pts = [a; xm, a(2); xm, b(2); b];
        end
    elseif size(via, "*") == 1 then
        pts = [a; via, a(2); via, b(2); b];
    else
        pts = [a; via; b];
    end
endfunction

// ---------------------------------------------------------------------------
// data-aftakking: SPLIT_f met middelpunt (x, y) achter [blok poort];
// gebruik daarna [ks 1] en [ks 2] als bron. via: zie nmv_link.
function [d, ks] = nmv_split(d, from, x, y, via)
    if ~exists("via", "local") then
        via = [];
    end
    [d, ks] = nmv_add_split(d, SPLIT_f("define"), x, y);
    d = nmv_link(d, from, [ks, 1], via);
endfunction

// ---------------------------------------------------------------------------
// klokbus: verbindt de event-uitgang src = [blok poort] met de blokken in
// rows. rows = list(list(busY, [k1 k2 ...]), ...): per rij een horizontale
// buslijn op hoogte busY, met een verticale aftakking naar elk blok.
// De rijen hangen aan een verticale "stam" onder de bron.
function d = nmv_clockbus(d, src, rows)
    s = nmv_peout(d, src(1), src(2));
    trunkX = s(1);
    cur = src;
    nr = size(rows);
    for r = 1:nr
        busY = rows(r)(1);
        ks_ = rows(r)(2);
        // doelen van links naar rechts
        xs = [];
        for k = ks_
            p = nmv_pein(d, k);
            xs = [xs, p(1)];
        end
        [xs, idx] = gsort(xs, "g", "i");
        ks_ = ks_(idx);

        // aftakking op de stam (behalve bij de laatste rij)
        if r < nr then
            [d, kt] = nmv_add_split(d, CLKSPLIT_f("define"), trunkX, busY);
            d = nmv_evlink_pts(d, cur, kt, [trunkX, busY]);
            rowsrc = [kt, 1];
            cur = [kt, 2];
        else
            rowsrc = cur;
        end

        // langs de bus
        for j = 1:size(ks_, "*")
            k = ks_(j);
            p = nmv_pein(d, k);
            if j < size(ks_, "*") then
                [d, kb] = nmv_add_split(d, CLKSPLIT_f("define"), p(1), busY);
                d = nmv_evlink_pts(d, rowsrc, kb, [p(1), busY]);
                d = nmv_evlink(d, [kb, 1], k);
                rowsrc = [kb, 2];
            else
                d = nmv_evlink_pts(d, rowsrc, k, [p(1), busY]);
            end
        end
    end
endfunction

// activatielink van [blok poort] naar blok k die door het buspunt bp gaat
function d = nmv_evlink_pts(d, from, k, bp)
    a = nmv_peout(d, from(1), from(2));
    b = nmv_pein(d, k);
    pts = a;
    if abs(a(2) - bp(2)) > 0.5 then
        pts = [pts; a(1), bp(2)];
    end
    if abs(a(1) - bp(1)) > 0.5 then
        pts = [pts; bp(1), bp(2)];
    end
    if abs(pts($, 1) - b(1)) > 0.5 | abs(pts($, 2) - b(2)) > 0.5 then
        pts = [pts; b];
    end
    if size(pts, 1) == 1 then
        pts = [pts; b];
    end
    d.objs($+1) = scicos_link(xx=pts(:, 1), yy=pts(:, 2), ct=[5, -1], ..
                              from=[from(1), from(2), 0], to=[k, 1, 1]);
endfunction

// ---------------------------------------------------------------------------
// nieuwe (lege) binnenkant van de HIL-superblock met activatie-ingang
// linksboven; de stam van de klokbus loopt op x = 30
function [d, kclk] = nmv_inner_new()
    d = scicos_diagram();
    clkin = CLKINV_f("define");
    clkin.model.ipar = 1;
    clkin.graphics.exprs = "1";
    [d, kclk] = nmv_add(d, clkin, 20, 20);
endfunction

// uitgangspoort n van de superblock
function blk = nmv_out(n)
    blk = OUT_f("define");
    blk.model.ipar = n;
    blk.graphics.exprs = string(n);
endfunction

// ---------------------------------------------------------------------------
// NodeMCU-blokken met parameters

function blk = nmv_adc(channels)
    blk = NODEMCU_ADC("define");
    blk.graphics.exprs = sci2exp(channels);
    blk.model.ipar = channels(:);
    blk.model.out = size(channels, "*");
endfunction

function blk = nmv_dac(channels)
    blk = NODEMCU_DAC("define");
    blk.graphics.exprs = sci2exp(channels);
    blk.model.ipar = channels(:);
    blk.model.in = size(channels, "*");
endfunction

function blk = nmv_di(bits)
    blk = NODEMCU_DI("define");
    blk.graphics.exprs = sci2exp(bits);
    blk.model.ipar = bits(:);
    blk.model.out = size(bits, "*");
endfunction

function blk = nmv_do(bits, thr_expr, thr)
    blk = NODEMCU_DO("define");
    blk.graphics.exprs = [sci2exp(bits); thr_expr];
    blk.model.ipar = bits(:);
    blk.model.rpar = thr;
    blk.model.in = size(bits, "*");
endfunction

// PWM-uitgang(en), één richting; full_expr = ingangswaarde voor 100 %
function blk = nmv_pwm(bits, full_expr, full)
    blk = NODEMCU_PWM("define");
    blk.graphics.exprs = [sci2exp(bits); full_expr; "1000"; "1"];
    blk.model.ipar = bits(:);
    blk.model.rpar = [full; 1000; 1];
    blk.model.in = size(bits, "*");
endfunction

// H-brug: typ 1 = L298N, bits [EN IN1 IN2]; typ 2 = IBT-4, bits [IN1 IN2];
// typ 3 = IBT-2, bits [RPWM LPWM EN]
function blk = nmv_hbridge(typ, bits, full_expr, full)
    blk = NODEMCU_HBRIDGE("define");
    blk.graphics.exprs = [string(typ); sci2exp(bits); full_expr; "1000"; "1"];
    blk.model.ipar = [typ; bits(:)];
    blk.model.rpar = [full; 1000; 1];
endfunction

// signaalgenerator: vorm 1 = sinus, 2 = blok, 3 = driehoek, 4 = zaagtand;
// A_expr/f_expr als tekst (mag contextvariabelen gebruiken), A/f numeriek.
// De klokperiode is de contextvariabele T.
function blk = nmv_gen(shape, A_expr, f_expr, A, f)
    blk = NODEMCU_GEN("define");
    blk.graphics.exprs = [string(shape); A_expr; f_expr; "0"; "0"; "T"];
    blk.model.ipar = shape;
    blk.model.rpar = [A; f; 0; 0; 0.002];
    blk.model.dstate = 0;
endfunction

// live parameter (NODEMCU_PARAM); mode 0 = constante, 1 = versterking y = p*u
function blk = nmv_param(name, init, pmin, pmax, mode)
    blk = NODEMCU_PARAM("define");
    blk.graphics.exprs = [name; string(init); string(pmin); string(pmax); string(mode)];
    blk.model.ipar = [mode; length(name); ascii(name)'];
    blk.model.rpar = [init; pmin; pmax];
    if mode == 1 then
        blk.graphics.pin = 0;
        blk.graphics.pein = [];
        blk.graphics.in_implicit = "E";
        blk.model.in = -1;
        blk.model.in2 = -2;
        blk.model.intyp = 1;
        blk.model.out = -1;
        blk.model.out2 = -2;
        blk.model.evtin = [];
        blk.model.dep_ut = [%t %f];
    end
endfunction

// ---------------------------------------------------------------------------
// standaardblokken

// constante (CONST_m); expr is een uitdrukking (mag contextvariabelen gebruiken),
// value de numerieke waarde ervan
function blk = nmv_const(expr, value)
    blk = CONST_m("define");
    blk.graphics.exprs = expr;
    blk.model.rpar = [];
    blk.model.opar = list(value);
    blk.model.out = size(value, 1);
    blk.model.out2 = size(value, 2);
endfunction

// versterking (GAINBLK, werkt ook op vectoren)
function blk = nmv_gain(expr, value)
    blk = GAINBLK("define");
    blk.graphics.exprs(1) = expr;
    blk.model.rpar = value;
endfunction

// begrenzer zonder zero-crossing (geschikt voor discrete code)
function blk = nmv_sat(maxv, minv)
    blk = SATURATION("define");
    blk.graphics.exprs = [string(maxv); string(minv); "0"];
    blk.model.rpar = [maxv; minv];
    blk.model.nzcross = 0;
    blk.model.nmode = 0;
endfunction

// discrete overdrachtsfunctie (DLR) met teller/noemer als tekst in z;
// de echte toestandsruimtematrices worden berekend bij evaluatie (zie nmv_finish)
function blk = nmv_dlr(num_expr, den_expr)
    blk = DLR("define");
    blk.graphics.exprs = [num_expr; den_expr];
endfunction

// multiplexer met n ingangen (scalars)
function blk = nmv_mux(n)
    blk = MUX("define");
    blk.graphics.exprs = string(n);
    blk.model.ipar = n;
    // eerst het aantal poorten in graphics zetten, anders zet Scilab model.in
    // terug naar 2 ingangen
    blk.graphics.pin = zeros(n, 1);
    blk.graphics.in_implicit = emptystr(n, 1) + "E";
    blk.model.in = -(1:n)';
    blk.model.in2 = ones(n, 1);
    blk.model.intyp = ones(n, 1);
    blk.model.out = 0;
endfunction

// scope (CSCOPE) met y-bereik [ymin, ymax], tijdvenster per [s] en
// grafisch venster nummer win
function blk = nmv_scope(ymin, ymax, per, win, title)
    blk = CSCOPE("define");
    e = blk.graphics.exprs;
    e(2) = string(win);
    e(5) = string(ymin);
    e(6) = string(ymax);
    e(7) = string(per);
    e(10) = title;
    blk.graphics.exprs = e;
    blk.model.rpar(2:4) = [ymin; ymax; per];
    blk.model.ipar(1) = win;
    blk.graphics.sz = [40, 40];
endfunction

// ---------------------------------------------------------------------------
// superblock met alleen een activatie-ingang en uitgangen met de gegeven
// groottes (vector); title = naam voor de codegeneratie
function sb = nmv_superblock(inner, title, outsizes)
    inner.props.title = title;
    sb = SUPER_f("define");
    sb.model.rpar = inner;
    sb.model.in = [];
    sb.model.in2 = [];
    sb.model.intyp = [];
    sb.model.out = outsizes(:);
    sb.model.out2 = ones(outsizes(:));
    sb.model.outtyp = ones(outsizes(:));
    sb.model.evtin = 1;
    n = size(outsizes, "*");
    sb.graphics.pin = [];
    sb.graphics.pout = zeros(n, 1);
    sb.graphics.pein = 0;
    sb.graphics.peout = [];
    sb.graphics.in_implicit = [];
    sb.graphics.out_implicit = emptystr(n, 1) + "E";
    sb.graphics.sz = [120, max(80, 60 * n)];
    sb.graphics.style = "SUPER_f;displayedLabel=" + title;
endfunction

// ---------------------------------------------------------------------------
// hoogste niveau: klok linksboven, superblock eronder, scopes rechts in een
// trap zodat geen enkele lijn een blok kruist.
// scopes = list(list(ymin, ymax, titel, tijdvenster), ...) in volgorde van
// de uitgangen.
function scs_m = nmv_toplevel(sb, scopes, context, tf, title)
    scs_m = scicos_diagram();
    scs_m.props.title = title;
    scs_m.props.context = context;
    scs_m.props.tf = tf;

    clk = NODEMCU_CLK("define");
    clk.graphics.exprs = ["T"; "clk_bit"; "1"; "clk_bron"];
    clk.model.ipar = 1;
    clk.model.opar = list([0; 1; 0]);
    if grep(context, "clk_bron") == [] then
        context = [context; "clk_bron = 1;   // klokbron: 1 = interne timer, 0 = J11-ingang"];
    end
    if grep(context, "verbinding") == [] then
        context = [context; "verbinding = 0;   // live verbinding: 0 = USB, 1 = WiFi-netwerk, 2 = hotspot"];
    end
    scs_m.props.context = context;
    [scs_m, kclk] = nmv_add(scs_m, clk, 40, 20);       // event-uitgang op x = 60

    // instellingen voor de live verbinding (blok zonder poorten)
    comm = NODEMCU_COMM("define");
    comm.graphics.exprs = ["verbinding"; "NodeMCU-HIL"; "nodemcuhil"; "47270"; "100"];
    [scs_m, kcomm] = nmv_add(scs_m, comm, 120, 20);
    [scs_m, ksb]  = nmv_add(scs_m, sb, 0, 140);        // midden op x = 60

    targets = ksb;
    nOut = size(scopes);
    for i = 1:nOut
        s = scopes(i);
        p = nmv_pout(scs_m, ksb, i);
        [scs_m, ksc] = nmv_add(scs_m, nmv_scope(s(1), s(2), s(4), i, s(3)), ..
                               220 + 90 * (i - 1), p(2) - 20);
        scs_m = nmv_link(scs_m, [ksb, i], [ksc, 1]);
        targets = [targets, ksc];
    end
    scs_m = nmv_clockbus(scs_m, [kclk, 1], list(list(100, targets)));
endfunction

// ---------------------------------------------------------------------------
// evalueer alle blokparameters met de context (rekent o.a. DLR-matrices en
// klokperiode uit) en sla op als .zcos
function nmv_finish(scs_m, filename)
    ok = %t;
    try
        %scicos_context = struct();
        [%scicos_context, ierr] = script2var(scs_m.props.context, %scicos_context);
        if ierr <> 0 then
            error("fout in de context");
        end
        %cpr = list();
        needcompile = 4;
        [scs_m, %cpr, needcompile, ok] = do_eval(scs_m, %cpr, %scicos_context);
    catch
        ok = %f;
        mprintf("Let op: automatische evaluatie mislukt (%s).\n", lasterror());
    end
    if ~ok then
        mprintf("Open het diagram en kies Simulatie > Context instellen > OK om de parameters te evalueren.\n");
    end
    global NMV_EVAL_OK
    NMV_EVAL_OK = ok;
    xcosDiagramToScilab(filename, scs_m);
    mprintf("Opgeslagen: %s\n", filename);
endfunction
