// nodemcu_builder.sce - bouwt de NodeMCU-HIL Xcos-bibliotheek voor de pc
//
// Gebruik (in Scilab, vanuit deze map):
//   exec nodemcu_builder.sce, -1;
//   exec nodemcu_loader.sce, -1;
//
// Revision: V0.1 (opzet)
// Modified: 11-12-2026

function nodemcu_xcos_builder()
    root = get_absolute_file_path("nodemcu_builder.sce");

    // ---- macros (interface functions) -------------------------------------
    macros_dir = fullfile(root, "macros");
    genlib("nodemcu_xcoslib", macros_dir, %t);

    // ---- C computational functions + host-HAL ----------------------------
    src_dir = fullfile(root, "src", "c");
    names = ["nodemcu_adc", "nodemcu_dac", "nodemcu_enc", "nodemcu_di", "nodemcu_do", "nodemcu_pwm", "nodemcu_hbridge", "nodemcu_gen", "nodemcu_param", "nodemcu_comm"];
    files = [names + ".c", "nodemcu_params.c", "nodemcu_hal_sim.c"];

    // scicos_block4.h zit in een binaire installatie onder include/scilab,
    // in een broninstallatie onder de modules.
    cflags = "-I""" + src_dir + """" + ..
             " -I""" + fullfile(SCI, "..", "..", "include", "scilab") + """" + ..
             " -I""" + fullfile(SCI, "modules", "scicos_blocks", "includes") + """" + ..
             " -I""" + fullfile(SCI, "modules", "scicos", "includes") + """";

    // Een eerder gelinkte versie eerst ontkoppelen: de .so overschrijven en
    // opnieuw linken terwijl de oude nog geladen is, laat Scilab crashen.
    for f = names
        [bOK, ilib] = c_link(f);
        if bOK then
            ulink(ilib);
        end
    end

    cur = pwd();
    cd(src_dir);
    ilib_for_link(names, files, [], "c", "", "loader.sce", "nodemcu_xcos", "", cflags);
    cd(cur);
endfunction

nodemcu_xcos_builder();
clear nodemcu_xcos_builder;
