// nodemcu_prepare_target.sci
//
// Zet de uitvoer van de Xcos-codegeneratie klaar in het PlatformIO-project
// target/esp32, zodat het model op de ESP32 kan worden gebouwd.
//
// Gebruik:
//   importXcosDiagram("mijn_regeling.zcos");        // geeft scs_m
//   // genereer eerst code van de superblock (rechtsklik > Code generation)
//   nodemcu_prepare_target(scs_m, "pad/naar/codegen/map", "HIL")
//   nodemcu_prepare_target(scs_m, "pad/naar/codegen/map", "HIL", 100)  // stream 100 Hz
//
// Wat het doet:
//   1. zoekt het NODEMCU_CLK-blok in het diagram en schrijft
//      target/esp32/include/nodemcu_target_config.h (ingangsbit, flank,
//      nominale periode, modelnaam) en de groottes van de superblock-
//      uitgangen (die op het board via de seriële poort worden gestreamd);
//   2. kopieert de benodigde scicos-headers uit de Scilab-installatie naar
//      target/esp32/include;
//   3. kopieert de gegenereerde .c-bestanden (behalve *_standalone.c en
//      *_void_io.c, die vervangen we door main.cpp) naar
//      target/esp32/generated.
//
// Revision: V0.1 (opzet)
// Modified: 11-12-2026

function nodemcu_prepare_target(scs_m, codegen_dir, model_name, stream_hz)
    if ~exists("stream_hz", "local") then
        stream_hz = 100;    // streamfrequentie van de scope-signalen [Hz]
    end
    root   = nodemcu_toolbox_root();
    target = fullfile(root, "target", "esp32");
    incdir = fullfile(target, "include");
    gendir = fullfile(target, "generated");

    // ---- 1. klokparameters uit het diagram halen -------------------------
    // (een Block mag niet met [] vergeleken worden, dus we tellen indices)
    kclk = 0;
    for i = 1:size(scs_m.objs)
        o = scs_m.objs(i);
        if typeof(o) == "Block" then
            if o.gui == "NODEMCU_CLK" then
                if kclk <> 0 then
                    error("nodemcu_prepare_target: meer dan één NODEMCU_CLK in het diagram.");
                end
                kclk = i;
            end
        end
    end
    if kclk == 0 then
        error("nodemcu_prepare_target: geen NODEMCU_CLK gevonden op het hoogste niveau van het diagram.");
    end
    clk = scs_m.objs(kclk);
    // periode uit de (geëvalueerde) SampleCLK in het klokblok, zodat ook
    // contextvariabelen zoals "T" werken
    period = clk.model.rpar.objs(1).model.rpar(1);
    dibit  = clk.model.ipar(1);
    edge   = clk.model.ipar(2);
    if edge == 1 then
        edge_str = "RISING";
    else
        edge_str = "FALLING";
    end

    // ---- superblock-uitgangen (scope-signalen) ---------------------------
    ksb = 0;
    for i = 1:size(scs_m.objs)
        o = scs_m.objs(i);
        if typeof(o) == "Block" then
            if typeof(o.model.sim) == "string" then
                if o.model.sim == "super" then
                    if ksb <> 0 then
                        error("nodemcu_prepare_target: meer dan één superblock op het hoogste niveau.");
                    end
                    ksb = i;
                end
            end
        end
    end
    if ksb == 0 then
        error("nodemcu_prepare_target: geen superblock gevonden op het hoogste niveau.");
    end
    sb = scs_m.objs(ksb);
    outsz = sb.model.out(:)';
    out2  = sb.model.out2(:)';
    if size(out2, "*") == size(outsz, "*") then
        outsz = outsz .* out2;
    end
    if or(outsz <= 0) then
        error("nodemcu_prepare_target: grootte van de superblock-uitgangen onbekend; simuleer het diagram eerst één keer.");
    end
    nout = size(outsz, "*");
    decim = max(1, round(1 / (stream_hz * period)));
    if nout == 0 then
        outsz_str = "{0}";
    else
        outsz_str = "{" + strcat(string(outsz), ", ") + "}";
    end

    hdr = [
        "// nodemcu_target_config.h"
        "// AUTOMATISCH GEGENEREERD door nodemcu_prepare_target() - niet met de hand aanpassen."
        msprintf("// Bron: %s", codegen_dir)
        ""
        "#ifndef NODEMCU_TARGET_CONFIG_H"
        "#define NODEMCU_TARGET_CONFIG_H"
        ""
        msprintf("#define HIL_MODEL_NAME          %s", model_name)
        msprintf("#define HIL_CLOCK_DI_BIT        %d", dibit)
        msprintf("#define HIL_CLOCK_EDGE          %s", edge_str)
        msprintf("#define HIL_CLOCK_PERIOD_S      %.9g", period)
        ""
        "// superblock-uitgangen: worden gestreamd naar de seriële poort"
        msprintf("#define HIL_N_OUT_PORTS         %d", nout)
        msprintf("#define HIL_OUT_SIZES           %s", outsz_str)
        msprintf("#define HIL_N_OUT_TOTAL         %d", sum([0, outsz]))
        msprintf("#define HIL_STREAM_DECIMATION   %d   // 1 op de %d stappen", decim, decim)
        ""
        "#endif // NODEMCU_TARGET_CONFIG_H"
    ];
    mputl(hdr, fullfile(incdir, "nodemcu_target_config.h"));

    // ---- 2. scicos-headers kopiëren --------------------------------------
    // Binaire installatie: SCI/../../include/scilab; broninstallatie: modules/...
    candidates = [fullfile(SCI, "..", "..", "include", "scilab")
                  fullfile(SCI, "modules", "scicos_blocks", "includes")
                  fullfile(SCI, "modules", "scicos", "includes")];
    headers = ["scicos_block4.h", "scicos_block.h", "scicos.h", "scicos_math.h", ..
               "scicos_print.h", "scicos_malloc.h", "scicos_free.h", ..
               "dynlib_scicos_blocks.h", "dynlib_scicos.h", "machine.h"];
    for h = headers
        copied = %f;
        for c = candidates'
            src = fullfile(c, h);
            if isfile(src) then
                copyfile(src, fullfile(incdir, h));
                copied = %t;
                break
            end
        end
        if ~copied then
            mprintf("nodemcu_prepare_target: waarschuwing, %s niet gevonden\n", h);
        end
    end

    // ---- 3. gegenereerde bronbestanden kopiëren ---------------------------
    old = findfiles(gendir, "*.c");
    for f = old'
        deletefile(fullfile(gendir, f));
    end
    files = findfiles(codegen_dir, "*.c");
    for f = files'
        if strindex(f, "_standalone.c") <> [] | strindex(f, "_void_io.c") <> [] then
            continue
        end
        copyfile(fullfile(codegen_dir, f), fullfile(gendir, f));
        mprintf("  gekopieerd: %s\n", f);
    end

    mprintf("Target klaar: %s\n", target);
    mprintf("Klok: DI bit %d, %s flank, nominale periode %g s\n", dibit, edge_str, period);
    mprintf("Scope-signalen: %d uitgang(en), %d waarden, gestreamd met %g Hz\n", nout, sum([0, outsz]), 1 / (decim * period));
    mprintf("Bouwen en flashen: cd %s && pio run -t upload\n", target);
endfunction

function root = nodemcu_toolbox_root()
    // De macros-map ligt direct onder de toolbox-root.
    [m, p] = libraryinfo("nodemcu_xcoslib");
    root = fullpath(fullfile(p, ".."));
endfunction
