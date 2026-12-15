// nodemcu_prepare_target.sci
//
// Zet de uitvoer van de Xcos-codegeneratie klaar in het PlatformIO-project
// target/esp32, zodat het model op de ESP32 kan worden gebouwd.
//
// Gebruik:
//   importXcosDiagram("mijn_regeling.zcos");        // geeft scs_m
//   // genereer eerst code van de superblock (rechtsklik > Code generation),
//   // in een EIGEN map (niet de toolbox-map), bijv. scilab/codegen/HIL
//   nodemcu_prepare_target(scs_m, "pad/naar/codegen/map", "HIL")
//   nodemcu_prepare_target(scs_m, "pad/naar/codegen/map", "HIL", 50)  // stream 50 Hz
//
// "HIL" is de naam die je in de codegeneratie-dialoog hebt gekozen
// (bestanden HIL.c, HIL_c.sci, ...).
//
// Wat het doet:
//   1. zoekt het NODEMCU_CLK-blok in het diagram en schrijft
//      target/esp32/include/nodemcu_target_config.h (ingangsbit, flank,
//      nominale periode, modelnaam, uitgangen voor de scopes);
//   2. leest <naam>_c.sci (gegenereerd blok) en schrijft de parameters
//      (rpar, ipar, opar, toestand z en oz) naar
//      target/esp32/generated/hil_model_data.c;
//   3. kopieert de benodigde scicos-headers uit de Scilab-installatie;
//   4. kopieert <naam>.c, <naam>_Cblocks.c en <naam>_void_io.c (lege
//      actuator/sensor-functies) naar target/esp32/generated.
//      (*_standalone.c en *_act_sens_events.c zijn niet nodig: main.cpp
//      neemt hun rol over.)
//
// Revision: V0.2
// Modified: 11-12-2026

function nodemcu_prepare_target(scs_m, codegen_dir, model_name, stream_hz)
    stream_given = exists("stream_hz", "local");
    if ~stream_given then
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
    // klokinstellingen: in opar (huidige versie) of in ipar (oudere diagrammen)
    if size(clk.model.opar) >= 1 then
        cs = double(clk.model.opar(1));
    else
        cs = clk.model.ipar;
    end
    dibit  = cs(1);
    edge   = cs(2);
    source = 0;
    if size(cs, "*") >= 3 then
        source = cs(3);                 // 0 = digitale ingang, 1 = interne timer
    end
    if edge == 1 then
        edge_str = "RISING";
    else
        edge_str = "FALLING";
    end

    // ---- elke PWM-uitgang mag maar door één blok worden aangestuurd ---------
    [allbits, pwmbits] = nm_do_bits(scs_m);
    for b = unique(pwmbits(:)')
        if sum(allbits == b) > 1 then
            error(msprintf("nodemcu_prepare_target: DO-bit %d wordt door meer dan één blok aangestuurd (NODEMCU_PWM, NODEMCU_HBRIDGE, NODEMCU_DO).", b));
        end
    end

    // ---- verbinding: NODEMCU_COMM-blok (optioneel) -------------------------
    kcomm = 0;
    for i = 1:size(scs_m.objs)
        o = scs_m.objs(i);
        if typeof(o) == "Block" then
            if o.gui == "NODEMCU_COMM" then
                kcomm = i;
            end
        end
    end
    if kcomm <> 0 then
        comm = scs_m.objs(kcomm);
        cs = double(comm.model.opar(1));          // [verbinding; poort; Hz]
        modes = ["usb", "netwerk", "hotspot"];
        e = comm.graphics.exprs;
        nodemcu_wifi(modes(cs(1) + 1), e(2), e(3), cs(2));
        if ~stream_given then
            stream_hz = cs(3);
        end
    end

    // ---- 2. gegenereerd blok inlezen ---------------------------------------
    if isdir(codegen_dir) then
        codegen_dir = fullpath(codegen_dir);   // relatief pad mag (t.o.v. pwd())
    end
    main_c = fullfile(codegen_dir, model_name + ".c");
    sci_c  = fullfile(codegen_dir, model_name + "_c.sci");
    if ~isfile(main_c) | ~isfile(sci_c) then
        error(msprintf("nodemcu_prepare_target: %s of %s niet gevonden. Klopt de map en de naam uit de codegeneratie?", main_c, sci_c));
    end
    exec(sci_c, -1);
    execstr("gblk = " + model_name + "_c(""define"");");
    m = gblk.model;

    if size(m.in, "*") > 0 then
        error("nodemcu_prepare_target: de superblock mag geen data-ingangen hebben; alle ingangen lopen via NODEMCU-blokken.");
    end
    if size(m.evtin, "*") <> 1 then
        error("nodemcu_prepare_target: de superblock moet precies één activatie-ingang hebben.");
    end

    outsz = m.out(:)' .* m.out2(:)';
    if or(outsz <= 0) then
        error("nodemcu_prepare_target: grootte van de superblock-uitgangen onbekend.");
    end
    if or(m.outtyp(:) <> 1) then
        error("nodemcu_prepare_target: alleen uitgangen van type double worden ondersteund.");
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
        msprintf("#define HIL_CLOCK_SOURCE        %d   // 0 = digitale ingang, 1 = interne timer", source)
        msprintf("#define HIL_CLOCK_PERIOD_US     %d", round(period * 1e6))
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

    // ---- modelparameters naar C ------------------------------------------
    old = findfiles(gendir, "*.c");
    for f = old'
        deletefile(fullfile(gendir, f));
    end
    src = [
        "// hil_model_data.c"
        "// AUTOMATISCH GEGENEREERD door nodemcu_prepare_target() uit " + model_name + "_c.sci"
        "// Parameters en begintoestand van het gegenereerde superblock-blok."
        ""
        "#include <math.h>"
        "#include ""hil_model_data.h"""
        ""
        nm_c_array("double", "HIL_RPAR", m.rpar, %f)
        nm_c_array("int",    "HIL_IPAR", m.ipar, %f)
        nm_c_array("double", "HIL_Z",    m.dstate, %f)
        msprintf("const int HIL_NRPAR = %d;", size(m.rpar, "*"))
        msprintf("const int HIL_NIPAR = %d;", size(m.ipar, "*"))
        msprintf("const int HIL_NZ    = %d;", size(m.dstate, "*"))
        ""
        nm_c_objlist("HIL_OZ",   m.odstate, %f)
        nm_c_objlist("HIL_OPAR", m.opar, %t)
    ];
    mputl(src, fullfile(gendir, "hil_model_data.c"));

    // ---- 3. scicos-headers kopiëren --------------------------------------
    // Binaire installatie: SCI/../../include/scilab; broninstallatie: modules/...
    candidates = [fullfile(SCI, "..", "..", "include", "scilab")
                  fullfile(SCI, "modules", "scicos_blocks", "includes")
                  fullfile(SCI, "modules", "scicos", "includes")
                  fullfile(SCI, "modules", "core", "includes")];
    headers = ["scicos_block4.h", "scicos_block.h", "scicos.h", "import.h", ..
               "machine.h", "scicos_malloc.h", "scicos_free.h", ..
               "dynlib_scicos.h", "scicos_math.h"];
    for h = headers
        copied = %f;
        for c = candidates'
            hsrc = fullfile(c, h);
            if isfile(hsrc) then
                copyfile(hsrc, fullfile(incdir, h));
                copied = %t;
                break
            end
        end
        if ~copied then
            mprintf("nodemcu_prepare_target: waarschuwing, %s niet gevonden\n", h);
        end
    end

    // ---- 4. gegenereerde bronbestanden kopiëren ---------------------------
    for f = [model_name + ".c", model_name + "_Cblocks.c", model_name + "_void_io.c"]
        if isfile(fullfile(codegen_dir, f)) then
            if f == model_name + ".c" then
                // malloc(0)/calloc(0) geven op de ESP32 NULL; de gegenereerde
                // initialisatie stopt dan halverwege (zie
                // include/nodemcu_codegen_compat.h). Daarom die header vooraan.
                txt = mgetl(fullfile(codegen_dir, f));
                txt = ["/* toegevoegd door nodemcu_prepare_target() */"
                       "#include ""nodemcu_codegen_compat.h"""
                       txt];
                mputl(txt, fullfile(gendir, f));
            else
                copyfile(fullfile(codegen_dir, f), fullfile(gendir, f));
            end
            mprintf("  gekopieerd: %s\n", f);
        end
    end

    mprintf("Target klaar: %s\n", target);
    if source == 1 then
        mprintf("Klok: interne timer van de ESP32, periode %g s\n", period);
    else
        mprintf("Klok: DI bit %d, %s flank, nominale periode %g s\n", dibit, edge_str, period);
    end
    mprintf("Scope-signalen: %d uitgang(en), %d waarden, gestreamd met %g Hz\n", nout, sum([0, outsz]), 1 / (decim * period));
    mprintf("Bouwen en flashen: cd %s && pio run -t upload\n", target);
endfunction

// ---------------------------------------------------------------------------
// hulpfuncties

function root = nodemcu_toolbox_root()
    // De macros-map ligt direct onder de toolbox-root.
    [m, p] = libraryinfo("nodemcu_xcoslib");
    root = fullpath(fullfile(p, ".."));
endfunction

// DO-bits die in het diagram (ook in superblocks) worden gebruikt: allbits van
// alle blokken met een digitale uitgang, pwmbits alleen van de PWM-blokken
function [allbits, pwmbits] = nm_do_bits(scs_m)
    allbits = [];
    pwmbits = [];
    for i = 1:size(scs_m.objs)
        o = scs_m.objs(i);
        if typeof(o) <> "Block" then
            continue
        end
        select o.gui
        case "NODEMCU_DO" then
            allbits = [allbits; o.model.ipar(:)];
        case "NODEMCU_PWM" then
            allbits = [allbits; o.model.ipar(:)];
            pwmbits = [pwmbits; o.model.ipar(:)];
        case "NODEMCU_HBRIDGE" then
            allbits = [allbits; o.model.ipar(2:$)];     // ipar(1) = type
            pwmbits = [pwmbits; o.model.ipar(2:$)];
        else
            if typeof(o.model.rpar) == "diagram" then
                [a, p] = nm_do_bits(o.model.rpar);
                allbits = [allbits; a];
                pwmbits = [pwmbits; p];
            end
        end
    end
endfunction

function s = nm_c_num(v)
    if isnan(v) then
        s = "NAN";
    elseif v == %inf then
        s = "HUGE_VAL";
    elseif v == -%inf then
        s = "-HUGE_VAL";
    else
        s = msprintf("%.17g", v);
    end
endfunction

// "type naam[] = {...};" (kolomsgewijs, zoals Scilab); lege array -> {0}
function lines = nm_c_array(ctype, name, v, isconst)
    v = double(v(:));
    if isconst then
        q = "const ";
    else
        q = "";
    end
    if size(v, "*") == 0 then
        lines = msprintf("%s%s %s[1] = {0};", q, ctype, name);
        return
    end
    vals = [];
    for k = 1:size(v, "*")
        vals = [vals, nm_c_num(v(k))];
    end
    lines = msprintf("%s%s %s[] = {", q, ctype, name);
    nv = size(vals, "*");
    for k = 1:8:nv
        lines = [lines; "    " + strcat(vals(k:min(k + 7, nv)), ", ") + ","];
    end
    lines = [lines; "};"];
endfunction

// lijst met objecten (odstate of opar) -> arrays + ptr/sz/typ-tabellen
// scicos-typecodes: 10 double, 81 int8, 82 int16, 84 int32,
//                   811 uint8, 812 uint16, 814 uint32
function lines = nm_c_objlist(name, l, isconst)
    n = size(l);
    lines = [];
    rows = []; cols = []; typs = [];
    for i = 1:n
        v = l(i);
        select inttype(v)
        case 0 then
            if typeof(v) <> "constant" | ~isreal(v) then
                error(msprintf("nodemcu_prepare_target: %s(%d) heeft een niet-ondersteund type (%s).", name, i, typeof(v)));
            end
            ct = "double"; tc = 10;
        case 1 then ct = "signed char";    tc = 81;
        case 2 then ct = "short";          tc = 82;
        case 4 then ct = "int";            tc = 84;
        case 11 then ct = "unsigned char";  tc = 811;
        case 12 then ct = "unsigned short"; tc = 812;
        case 14 then ct = "unsigned int";   tc = 814;
        else
            error(msprintf("nodemcu_prepare_target: %s(%d) heeft een niet-ondersteund type.", name, i));
        end
        lines = [lines; nm_c_array(ct, msprintf("%s_%d", name, i - 1), v, isconst)];
        rows = [rows, size(v, 1)];
        cols = [cols, size(v, 2)];
        typs = [typs, tc];
    end
    lines = [lines; msprintf("const int %s_N = %d;", name, n)];
    if n == 0 then
        lines = [lines
                 msprintf("void *%s_PTR[1] = {0};", name)
                 msprintf("int %s_SZ[2] = {0, 0};", name)
                 msprintf("int %s_TYP[1] = {0};", name)];
    else
        ptrs = [];
        for i = 1:n
            ptrs = [ptrs, msprintf("(void *)%s_%d", name, i - 1)];
        end
        lines = [lines
                 msprintf("void *%s_PTR[] = {%s};", name, strcat(ptrs, ", "))
                 msprintf("int %s_SZ[] = {%s};", name, strcat(string([rows, cols]), ", "))
                 msprintf("int %s_TYP[] = {%s};", name, strcat(string(typs), ", "))];
    end
    lines = [lines; ""];
endfunction
