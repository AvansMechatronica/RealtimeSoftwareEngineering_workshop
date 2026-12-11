// nodemcu_loader.sce - laadt de NodeMCU-HIL Xcos-bibliotheek en het palet
//
// Revision: V0.1 (opzet)
// Modified: 11-12-2026

nodemcu_xcos_root = get_absolute_file_path("nodemcu_loader.sce");

// interface functions (gebouwd door builder.sce)
nodemcu_xcoslib = lib(fullfile(nodemcu_xcos_root, "macros"));

// gedeelde bibliotheek met computational functions + host-HAL
exec(fullfile(nodemcu_xcos_root, "src", "c", "loader.sce"), -1);

// palet in de Xcos-palettenbrowser
loadXcosLibs();
loadScicos();
exec(fullfile(nodemcu_xcos_root, "etc", "nodemcu_palette.sce"), -1);

clear nodemcu_xcos_root;
