// nodemcu_live.sci
//
// Live venster voor het model dat op het board draait:
//   - links: grafieken van de scope-signalen (de uitgangen van de superblock),
//     één grafiek per uitgang, net als de scopes in Xcos. Naast elke grafiek
//     staat per signaal de waarde als getal: het gemiddelde over de laatste
//     0,5 s, elke 0,5 s bijgewerkt;
//   - rechts: een schuifregelaar per live parameter (NODEMCU_PARAM-blok).
//     Verschuiven stuurt direct "set <naam> <waarde>" naar het board.
//     In het veld erboven kun je de waarde ook intypen (Enter om te bevestigen).
//     Met "Opslaan" en "Laden" bewaar je de waarden in een bestand en zet je
//     ze terug (zie nodemcu_save_params en nodemcu_load_params).
//
// Gebruik (eerst tools/nodemcu_bridge.py starten):
//   nodemcu_live()          // tijdvenster 5 s
//   nodemcu_live(10)        // tijdvenster 10 s
//   nodemcu_live(5, 30)     // stopt vanzelf na 30 s
// Stoppen: sluit het venster.
//
// Revision: V0.4
// Modified: 01-01-2027

function f = nodemcu_live(window, duration, visible)
    if ~exists("window", "local") then
        window = 5;
    end
    if window <= 0 then
        window = 5;             // 0 = standaard tijdvenster
    end
    if ~exists("duration", "local") then
        duration = 0;
    end
    if ~exists("visible", "local") then
        visible = %t;
    end
    global NODEMCU_CONN
    if typeof(NODEMCU_CONN) <> "st" then
        nodemcu_connect();
    end

    // ---- parameters ophalen -------------------------------------------------
    [pnames, pvals] = nodemcu_params(%t);
    np = size(pnames, "*");

    // ---- venster ------------------------------------------------------------
    f = figure("figure_name", "NodeMCU HIL live", "dockable", "off", ..
               "infobar_visible", "off", "toolbar_visible", "off", ..
               "menubar_visible", "off", "background", -2);
    if ~visible then
        f.visible = "off";
    end
    f.figure_size = [1000, 620];
    plotw = 0.72;                       // deel van de breedte voor grafieken
    valuew = 0.13;                      // daarvan voor de getallen ernaast
    tmean = 0.5;                        // middelingstijd van de getallen [s]
    panelx = 1000 * plotw + 15;

    uicontrol(f, "style", "text", "units", "normalized", "fontsize", 9, ..
              "string", "gemiddeld over 0,5 s", "backgroundcolor", [1 1 1], ..
              "position", [plotw - valuew, 0.955, valuew, 0.035]);

    sliders = list(); vedits = list(); lastsent = zeros(np, 1);
    lastset = -%inf;            // tijdstip (toc) van het laatste set-commando
    uicontrol(f, "style", "text", "string", "Parameters", ..
              "fontweight", "bold", "position", [panelx, 556, 70, 22], ..
              "backgroundcolor", [1 1 1]);
    // De knoppen zetten alleen een vlag; de lus hieronder doet het werk, zodat
    // er nooit twee dingen tegelijk van de verbinding lezen.
    // callback_type 10: anders wacht Scilab met de callback tot de lus klaar is.
    if np > 0 then
        bsave = uicontrol(f, "style", "pushbutton", "string", "Opslaan", ..
                  "position", [panelx + 72, 556, 82, 22], "margins", [0 0 0 0], "userdata", 0, ..
                  "callback", "set(gcbo, ""userdata"", 1);", "callback_type", 10);
        bload = uicontrol(f, "style", "pushbutton", "string", "Laden", ..
                  "position", [panelx + 158, 556, 82, 22], "margins", [0 0 0 0], "userdata", 0, ..
                  "callback", "set(gcbo, ""userdata"", 1);", "callback_type", 10);
        fstatus = uicontrol(f, "style", "text", "fontsize", 9, "string", "", ..
                  "position", [panelx, 540, 240, 15], "backgroundcolor", [1 1 1]);
    end
    paramdir = pwd();           // map waarin de bestandsvensters openen
    if np == 0 then
        uicontrol(f, "style", "text", "string", "(geen NODEMCU_PARAM-blokken)", ..
                  "position", [panelx, 530, 240, 22], "backgroundcolor", [1 1 1]);
    end
    for i = 1:np
        y = 520 - (i - 1) * 75;
        uicontrol(f, "style", "text", "string", pnames(i), "fontweight", "bold", ..
                  "position", [panelx, y, 120, 22], "backgroundcolor", [1 1 1]);
        // invulveld: Enter of het veld verlaten zet de vlag, zie de lus
        vedits(i) = uicontrol(f, "style", "edit", "string", nm_num2str(pvals(i, 1)), ..
                  "position", [panelx + 130, y - 1, 110, 24], "horizontalalignment", "right", ..
                  "backgroundcolor", [1 1 1], "userdata", 0, ..
                  "callback", "set(gcbo, ""userdata"", 1);", "callback_type", 10);
        sliders(i) = uicontrol(f, "style", "slider", "min", pvals(i, 2), "max", pvals(i, 3), ..
                  "value", pvals(i, 1), "sliderstep", [0.01, 0.1], ..
                  "position", [panelx, y - 28, 240, 24]);
        lastsent(i) = pvals(i, 1);
        uicontrol(f, "style", "text", "fontsize", 9, ..
                  "string", msprintf("%g .. %g", pvals(i, 2), pvals(i, 3)), ..
                  "position", [panelx, y - 48, 240, 18], "backgroundcolor", [1 1 1]);
    end

    // ---- lusvariabelen -------------------------------------------------------
    names = [];                 // namen van de signalen (H-regel)
    T = []; V = [];             // tijd en waarden (kolom per signaal)
    axs = list(); lines_ = list(); cols = list();
    ylims = []; ytime = [];     // y-bereik per grafiek, en wanneer het is gezet
    values = list();            // tekstveld per signaal (gemiddelde waarde)
    colors = [2, 5, 3, 6, 13, 19, 25, 32];
    tic(); lastdraw = 0; lastmean = 0;
    host = NODEMCU_CONN.host; port = NODEMCU_CONN.port;
    lastrx = 0;                 // tijdstip (toc) van de laatste ontvangen regel

    while is_handle_valid(f)
        // ---- binnenkomende regels -------------------------------------------
        try
            ls = nodemcu_readlines(2000);
            if ls <> [] then
                lastrx = toc();
            elseif toc() - lastrx > 2 then
                // stil: een commando sturen, dan blijkt of het board er nog is
                lastrx = toc();
                nodemcu_send("list");
            end
        catch
            // board herstart of WiFi weg: opnieuw verbinden en doorgaan
            nodemcu_reconnect(host, port);
            ls = [];
            lastrx = toc();
            // na een herstart gelden weer de beginwaarden: schuifregelaars
            // gelijkzetten met wat het board nu gebruikt
            lastsent = nm_sync_sliders(f, pnames, sliders, vedits, lastsent);
        end
        for i = 1:size(ls, "*")
            l = ls(i);
            c = part(l, 1);
            if c == "D" then
                v = strtod(tokens(l, " "))';
                v = v(2:$);
                if size(v, "*") == size(names, "*") + 1 then
                    if T <> [] then
                        if v(1) < T($) then     // board herstart: tijd begint opnieuw
                            T = []; V = [];
                        end
                    end
                    T = [T; v(1)];
                    V = [V; v(2:$)];
                end
            elseif c == "H" then
                t = tokens(l, " ");
                newnames = t(2:$)';
                if or(size(newnames) <> size(names)) | or(newnames <> names) then
                    names = newnames;
                    T = []; V = [];
                    // grafieken opnieuw opbouwen: één per uitgang p<n>
                    delete(f.children(f.children.type == "Axes"));
                    for k = 1:size(values)
                        delete(values(k));
                    end
                    values = list();
                    ports = [];
                    for k = 1:size(names, "*")
                        q = tokens(names(k), "_");
                        ports = [ports; q(1)];
                    end
                    uports = unique(ports);
                    nports = size(uports, "*");
                    axs = list(); lines_ = list(); cols = list();
                    ylims = []; ytime = [];
                    f.immediate_drawing = "off";
                    for k = 1:nports
                        a = newaxes(f);
                        a.axes_bounds = [0, (k - 1) / nports, plotw - valuew, 1 / nports];
                        a.margins = [0.1, 0.03, 0.12, 0.12];
                        a.title.text = "uitgang " + part(uports(k), 2:$);
                        a.grid = [color("gray"), color("gray")];
                        a.axes_visible = ["on", "on", "on"];
                        a.box = "on";
                        if k == nports then
                            a.x_label.text = "tijd t.o.v. nu [s]";
                        end
                        a.data_bounds = [-window, -1; 0, 1];
                        a.auto_scale = "off";
                        ylims(k, 1:2) = [-1, 1];
                        ytime(k) = -%inf;
                        idx = find(ports == uports(k));
                        cols(k) = idx;
                        lk = list();
                        for j = 1:size(idx, "*")
                            xpoly([0, 1], [0, 0]);
                            e = gce();
                            e.foreground = colors(modulo(j - 1, size(colors, "*")) + 1);
                            e.thickness = 2;
                            lk(j) = e;
                            // getal in de kleur van de lijn, naast de grafiek
                            h = min(0.035, 0.85 / nports / size(idx, "*"));
                            ytop = min(0.95, 1 - (k - 1) / nports - 0.1 / nports);
                            values(idx(j)) = uicontrol(f, "style", "text", ..
                                "units", "normalized", "string", names(idx(j)), ..
                                "position", [plotw - valuew, ytop - j * h, valuew - 0.005, h], ..
                                "fontweight", "bold", "backgroundcolor", [1 1 1], ..
                                "foregroundcolor", f.color_map(e.foreground, :));
                        end
                        legend(a, names(idx), "in_upper_left");
                        lines_(k) = lk;
                        axs(k) = a;
                    end
                    // lege standaard-assen opruimen
                    ax0 = f.children(f.children.type == "Axes");
                    for k = 1:size(ax0, "*")
                        if ax0(k).children == [] then
                            delete(ax0(k));
                        end
                    end
                    f.immediate_drawing = "on";
                end
            elseif part(l, 1:6) == "#param" then
                t = tokens(l, " ");
                k = find(pnames == t(2));
                if k <> [] & toc() - lastset > 1 then
                    // Alleen overnemen als het board iets anders gebruikt (bijv.
                    // gezet via de seriële monitor). Antwoorden op eigen
                    // commando's overslaan: die lopen achter bij het schuiven,
                    // en het veld mag niet veranderen terwijl je typt.
                    v = strtod(t(3));
                    if v <> strtod(nm_num2str(lastsent(k))) then
                        lastsent(k) = nm_show(sliders(k), vedits(k), v);
                    end
                end
            elseif l <> "" & part(l, 1:4) <> "#end" then
                mprintf("board: %s\n", l);
            end
        end

        // ---- invulvelden -------------------------------------------------------
        for i = 1:np
            if ~is_handle_valid(f) then
                break
            end
            h = vedits(i);
            if h.userdata <> 1 then
                continue
            end
            h.userdata = 0;
            [v, rest] = strtod(stripblanks(strsubst(h.string, ",", "."), %t));
            if stripblanks(h.string) == "" | rest <> "" | isnan(v) | isinf(v) then
                fstatus.string = pnames(i) + ": geen geldig getal";
                h.string = nm_num2str(lastsent(i));
                continue
            end
            if v == strtod(nm_num2str(lastsent(i))) then
                h.string = nm_num2str(lastsent(i));
                continue        // niet veranderd
            end
            vb = min(max(v, pvals(i, 2)), pvals(i, 3));
            try
                nodemcu_send(msprintf("set %s %.9g", pnames(i), vb));
            catch
                break           // verbinding weg: de volgende ronde verbindt opnieuw
            end
            lastset = toc();
            lastsent(i) = nm_show(sliders(i), h, vb);
            if vb <> v then
                fstatus.string = msprintf("%s begrensd op %g", pnames(i), vb);
            else
                fstatus.string = "";
            end
        end

        // ---- schuifregelaars --------------------------------------------------
        for i = 1:np
            if ~is_handle_valid(f) then
                break
            end
            hs = sliders(i);
            sv = hs.value;
            if abs(sv - lastsent(i)) > 1e-9 * max(1, abs(sv)) then
                try
                    nodemcu_send(msprintf("set %s %.6g", pnames(i), sv));
                catch
                    break       // verbinding weg: de volgende ronde verbindt opnieuw
                end
                lastset = toc();
                lastsent(i) = sv;
                h = vedits(i);
                h.string = nm_num2str(sv);
            end
        end

        // ---- parameters opslaan of laden ---------------------------------------
        if np > 0 & is_handle_valid(f) then
            dosave = bsave.userdata == 1;
            doload = ~dosave & bload.userdata == 1;
            if dosave | doload then
                fn = "";
                notes = [];
                msg = "";
                try
                    if dosave then
                        fn = uiputfile("*.txt", paramdir, "Parameters opslaan");
                    else
                        fn = uigetfile("*.txt", paramdir, "Parameters laden");
                    end
                    if fn == [] then
                        fn = "";
                    end
                    if fn <> "" then
                        paramdir = fileparts(fn);
                        // wat tijdens het kiezen is binnengekomen overslaan
                        while size(nodemcu_readlines(2000), "*") == 2000
                        end
                        if dosave then
                            fn = nodemcu_save_params(fn);
                        else
                            [fn, notes] = nodemcu_load_params(fn);
                        end
                    end
                catch
                    msg = lasterror();
                end
                lastrx = toc();
                if ~is_handle_valid(f) then
                    break       // venster gesloten tijdens het kiezen
                end
                // verbinding weg: de volgende ronde verbindt opnieuw en zet dan
                // ook de schuifregelaars gelijk
                if doload & fn <> "" & typeof(NODEMCU_CONN) == "st" then
                    // ook na een fout: laten zien wat het board nu gebruikt
                    try
                        lastsent = nm_sync_sliders(f, pnames, sliders, vedits, lastsent);
                    catch
                        msg = lasterror();
                    end
                end
                if msg <> "" then
                    fstatus.string = "mislukt";
                    messagebox(msg, "Live parameters", "error");
                elseif fn <> "" then
                    [d, name, ext] = fileparts(fn);
                    if dosave then
                        fstatus.string = "opgeslagen: " + name + ext;
                    else
                        fstatus.string = "geladen: " + name + ext;
                    end
                    if notes <> [] then
                        messagebox(notes, "Parameters geladen", "warning");
                    end
                end
                // pas nu: een tweede klik tijdens het kiezen telt niet
                bsave.userdata = 0;
                bload.userdata = 0;
            end
        end

        // ---- grafieken bijwerken (10x per seconde) ----------------------------
        if toc() - lastdraw > 0.1 & T <> [] & is_handle_valid(f) then
            lastdraw = toc();
            keep = find(T >= T($) - max(window, tmean));
            T = T(keep); V = V(keep, :);
            // getallen: gemiddelde over de laatste tmean seconden
            if toc() - lastmean > tmean then
                lastmean = toc();
                vm = mean(V(find(T > T($) - tmean), :), "r");
                for k = 1:size(values)
                    h = values(k);
                    h.string = msprintf("%s = %.3f", names(k), vm(k));
                end
            end
            f.immediate_drawing = "off";
            for k = 1:size(axs)
                idx = cols(k);
                ymin = min(V(:, idx)); ymax = max(V(:, idx));
                if ymax - ymin < 1e-9 then
                    ymin = ymin - 1; ymax = ymax + 1;
                end
                lk = lines_(k);
                for j = 1:size(idx, "*")
                    e = lk(j);
                    e.data = [T - T($), V(:, idx(j))];
                end
                // Elke wijziging van data_bounds kost Scilab ruim 1 MB geheugen
                // dat niet vrijkomt. De tijdas staat daarom vast (-window..0)
                // en het y-bereik verandert alleen als het signaal er niet meer
                // in past, of na 5 s als het bereik veel te ruim is.
                span = ylims(k, 2) - ylims(k, 1);
                if ymin < ylims(k, 1) | ymax > ylims(k, 2) | ..
                   (span > 4 * (ymax - ymin) & toc() - ytime(k) > 5) then
                    m = 0.25 * (ymax - ymin);
                    ylims(k, 1:2) = [ymin - m, ymax + m];
                    ytime(k) = toc();
                    a = axs(k);
                    a.data_bounds = [-window, ylims(k, 1); 0, ylims(k, 2)];
                end
            end
            f.immediate_drawing = "on";
        end

        if duration > 0 & toc() > duration then
            break
        end
        sleep(20);
    end
endfunction

// schuifregelaars en getallen gelijkzetten met wat het board nu gebruikt
function lastsent = nm_sync_sliders(f, pnames, sliders, vedits, lastsent)
    [pn, pv] = nodemcu_params(%t);
    for i = 1:size(pnames, "*")
        k = find(pn == pnames(i));
        if k <> [] & is_handle_valid(f) then
            lastsent(i) = nm_show(sliders(i), vedits(i), pv(k(1), 1));
        end
    end
endfunction

// waarde tonen in de schuifregelaar en het invulveld
function v = nm_show(hs, h, v)
    hs.value = v;
    v = hs.value;
    h.string = nm_num2str(v);
endfunction

// zes cijfers, net als het board
function s = nm_num2str(v)
    s = msprintf("%.6g", v);
endfunction
