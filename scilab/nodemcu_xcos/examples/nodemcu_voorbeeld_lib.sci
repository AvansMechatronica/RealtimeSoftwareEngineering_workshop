// nodemcu_voorbeeld_lib.sci
//
// Hulpfuncties om de voorbeelddiagrammen via een script op te bouwen.
// Elk voorbeeld (voorbeeld*.sce) gebruikt dezelfde opbouw:
//
//   hoogste niveau:  NODEMCU_CLK --activatie--> superblock "HIL"
//                                   \---------> scopes (CSCOPE)
//                    superblock-uitgangen -----> scopes
//
//   in de superblock: CLKINV_f (activatie-ingang) --> alle blokken met een
//                    activatie-ingang (via CLKSPLIT_f-ketens),
//                    OUT_f-poorten voor de signalen die je wilt zien.
//
// Bij simulatie op de pc tonen de scopes de signalen. Op het board worden de
// superblock-uitgangen via de seriële poort gestreamd (Teleplot-formaat), zie
// HANDLEIDING.md.
//
// Revision: V0.1 (opzet)
// Modified: 11-12-2026

// ---------------------------------------------------------------------------
// blok toevoegen op positie (x, y); geeft index terug
function [d, k] = nmv_add(d, blk, x, y)
    blk.graphics.orig = [x, y];
    d.objs($+1) = blk;
    k = size(d.objs);
endfunction

// ---------------------------------------------------------------------------
// datalink van [blok poort] naar [blok poort]
function d = nmv_link(d, from, to)
    g1 = d.objs(from(1)).graphics;
    g2 = d.objs(to(1)).graphics;
    xx = [g1.orig(1) + g1.sz(1); g2.orig(1)];
    yy = [g1.orig(2) + g1.sz(2) / 2; g2.orig(2) + g2.sz(2) / 2];
    d.objs($+1) = scicos_link(xx=xx, yy=yy, ct=[1, 1], ..
                              from=[from(1), from(2), 0], to=[to(1), to(2), 1]);
endfunction

// ---------------------------------------------------------------------------
// activatielink van [blok poort] naar [blok poort]
function d = nmv_evlink(d, from, to)
    g1 = d.objs(from(1)).graphics;
    g2 = d.objs(to(1)).graphics;
    xx = [g1.orig(1) + g1.sz(1) / 2; g2.orig(1) + g2.sz(1) / 2];
    yy = [g1.orig(2); g2.orig(2) + g2.sz(2)];
    d.objs($+1) = scicos_link(xx=xx, yy=yy, ct=[5, -1], ..
                              from=[from(1), from(2), 0], to=[to(1), to(2), 1]);
endfunction

// ---------------------------------------------------------------------------
// data-aftakking: SPLIT_f achter [blok poort]; gebruik daarna [ks 1] en [ks 2]
function [d, ks] = nmv_split(d, from, x, y)
    [d, ks] = nmv_add(d, SPLIT_f("define"), x, y);
    d = nmv_link(d, from, [ks, 1]);
endfunction

// ---------------------------------------------------------------------------
// verbindt event-uitgang src = [blok poort] met ALLE blokken in d die een
// activatie-ingang hebben (behalve splits), via een keten van CLKSPLIT_f.
// Roep dit aan nadat alle blokken zijn toegevoegd.
function d = nmv_activate_all(d, src)
    targets = [];
    for k = 1:size(d.objs)
        o = d.objs(k);
        if typeof(o) == "Block" then
            if size(o.model.evtin, "*") > 0 & o.gui <> "CLKSPLIT_f" then
                targets = [targets, k];
            end
        end
    end
    n = size(targets, "*");
    if n == 0 then
        return
    end
    cur = src;
    for i = 1:n - 1
        g = d.objs(targets(i)).graphics;
        [d, ks] = nmv_add(d, CLKSPLIT_f("define"), g.orig(1) + g.sz(1) / 2, g.orig(2) + g.sz(2) + 30);
        d = nmv_evlink(d, cur, [ks, 1]);
        d = nmv_evlink(d, [ks, 1], [targets(i), 1]);
        cur = [ks, 2];
    end
    d = nmv_evlink(d, cur, [targets(n), 1]);
endfunction

// ---------------------------------------------------------------------------
// nieuwe (lege) binnenkant van de HIL-superblock met activatie-ingang
function [d, kclk] = nmv_inner_new()
    d = scicos_diagram();
    clkin = CLKINV_f("define");
    clkin.model.ipar = 1;
    clkin.graphics.exprs = "1";
    [d, kclk] = nmv_add(d, clkin, 0, 300);
endfunction

// uitgangspoort n van de superblock
function blk = nmv_out(n)
    blk = OUT_f("define");
    blk.model.ipar = n;
    blk.graphics.exprs = string(n);
endfunction

// ---------------------------------------------------------------------------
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
    blk.graphics.exprs = expr;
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
    sb.graphics.sz = [100, 80];
    sb.graphics.style = "SUPER_f;displayedLabel=" + title;
endfunction

// ---------------------------------------------------------------------------
// hoogste niveau: klok + superblock + één scope per superblock-uitgang.
// scopes = list(list(ymin, ymax, titel, tijdvenster), ...) in volgorde van
// de uitgangen.
function scs_m = nmv_toplevel(sb, scopes, context, tf, title)
    scs_m = scicos_diagram();
    scs_m.props.title = title;
    scs_m.props.context = context;
    scs_m.props.tf = tf;

    clk = NODEMCU_CLK("define");
    clk.graphics.exprs = ["T"; "clk_bit"; "1"];
    [scs_m, kclk] = nmv_add(scs_m, clk, 0, 300);
    [scs_m, ksb]  = nmv_add(scs_m, sb, 100, 150);

    nOut = size(scopes);
    for i = 1:nOut
        s = scopes(i);
        [scs_m, ksc] = nmv_add(scs_m, nmv_scope(s(1), s(2), s(4), i, s(3)), 300, 300 - 100 * i);
        scs_m = nmv_link(scs_m, [ksb, i], [ksc, 1]);
    end
    scs_m = nmv_activate_all(scs_m, [kclk, 1]);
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
    xcosDiagramToScilab(filename, scs_m);
    mprintf("Opgeslagen: %s\n", filename);
endfunction
