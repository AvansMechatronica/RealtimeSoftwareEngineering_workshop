// nodemcu_live.sci
//
// Live venster voor het model dat op het board draait:
//   - links: grafieken van de scope-signalen (de uitgangen van de superblock),
//     één grafiek per uitgang, net als de scopes in Xcos;
//   - rechts: een schuifregelaar per live parameter (NODEMCU_PARAM-blok).
//     Verschuiven stuurt direct "set <naam> <waarde>" naar het board.
//
// Gebruik (eerst tools/nodemcu_bridge.py starten):
//   nodemcu_live()          // tijdvenster 5 s
//   nodemcu_live(10)        // tijdvenster 10 s
//   nodemcu_live(5, 30)     // stopt vanzelf na 30 s
// Stoppen: sluit het venster.
//
// Revision: V0.1
// Modified: 11-12-2026

function f = nodemcu_live(window, duration, visible)
    if ~exists("window", "local") then
        window = 5;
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
    panelx = 1000 * plotw + 15;

    sliders = list(); vtexts = list(); lastsent = zeros(np, 1);
    uicontrol(f, "style", "text", "string", "Live parameters", ..
              "fontweight", "bold", "position", [panelx, 560, 240, 22], ..
              "backgroundcolor", [1 1 1]);
    if np == 0 then
        uicontrol(f, "style", "text", "string", "(geen NODEMCU_PARAM-blokken)", ..
                  "position", [panelx, 530, 240, 22], "backgroundcolor", [1 1 1]);
    end
    for i = 1:np
        y = 520 - (i - 1) * 75;
        uicontrol(f, "style", "text", "string", pnames(i), "fontweight", "bold", ..
                  "position", [panelx, y, 120, 22], "backgroundcolor", [1 1 1]);
        vtexts(i) = uicontrol(f, "style", "text", "string", msprintf("%.4g", pvals(i, 1)), ..
                  "position", [panelx + 120, y, 120, 22], "horizontalalignment", "right", ..
                  "backgroundcolor", [1 1 1]);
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
    colors = [2, 5, 3, 6, 13, 19, 25, 32];
    tic(); lastdraw = 0;

    while is_handle_valid(f)
        // ---- binnenkomende regels -------------------------------------------
        ls = nodemcu_readlines(2000);
        for i = 1:size(ls, "*")
            l = ls(i);
            c = part(l, 1);
            if c == "D" then
                v = strtod(tokens(l, " "))';
                v = v(2:$);
                if size(v, "*") == size(names, "*") + 1 then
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
                    ports = [];
                    for k = 1:size(names, "*")
                        q = tokens(names(k), "_");
                        ports = [ports; q(1)];
                    end
                    uports = unique(ports);
                    nports = size(uports, "*");
                    axs = list(); lines_ = list(); cols = list();
                    f.immediate_drawing = "off";
                    for k = 1:nports
                        a = newaxes(f);
                        a.axes_bounds = [0, (k - 1) / nports, plotw, 1 / nports];
                        a.margins = [0.1, 0.03, 0.12, 0.12];
                        a.title.text = "uitgang " + part(uports(k), 2:$);
                        a.grid = [color("gray"), color("gray")];
                        a.axes_visible = ["on", "on", "on"];
                        a.box = "on";
                        if k == nports then
                            a.x_label.text = "tijd [s]";
                        end
                        idx = find(ports == uports(k));
                        cols(k) = idx;
                        lk = list();
                        for j = 1:size(idx, "*")
                            xpoly([0, 1], [0, 0]);
                            e = gce();
                            e.foreground = colors(modulo(j - 1, size(colors, "*")) + 1);
                            e.thickness = 2;
                            lk(j) = e;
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
                if k <> [] then
                    h = vtexts(k);
                    h.string = msprintf("%.4g", strtod(t(3)));
                end
            elseif l <> "" & part(l, 1:4) <> "#end" then
                mprintf("board: %s\n", l);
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
                nodemcu_send(msprintf("set %s %.6g", pnames(i), sv));
                lastsent(i) = sv;
                h = vtexts(i);
                h.string = msprintf("%.4g", sv);
            end
        end

        // ---- grafieken bijwerken (10x per seconde) ----------------------------
        if toc() - lastdraw > 0.1 & T <> [] & is_handle_valid(f) then
            lastdraw = toc();
            keep = find(T >= T($) - window);
            T = T(keep); V = V(keep, :);
            f.immediate_drawing = "off";
            for k = 1:size(axs)
                idx = cols(k);
                ymin = min(V(:, idx)); ymax = max(V(:, idx));
                if ymax - ymin < 1e-9 then
                    ymin = ymin - 1; ymax = ymax + 1;
                end
                m = 0.08 * (ymax - ymin);
                lk = lines_(k);
                for j = 1:size(idx, "*")
                    e = lk(j);
                    e.data = [T, V(:, idx(j))];
                end
                a = axs(k);
                a.data_bounds = [max(T($) - window, T(1)), ymin - m; ..
                                 max(T($), T(1) + 1e-3), ymax + m];
            end
            f.immediate_drawing = "on";
        end

        if duration > 0 & toc() > duration then
            break
        end
        sleep(20);
    end
endfunction
