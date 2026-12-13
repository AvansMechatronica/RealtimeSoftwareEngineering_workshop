// nodemcu_palette.sce - maakt het palet "NodeMCU HIL" aan in Xcos
//
// TODO: eigen iconen in images/ (svg voor het blok, png/gif voor het palet)
// en die meegeven als 2e en 3e argument van xcosPalAddBlock.
//
// Revision: V0.1 (opzet)
// Modified: 11-12-2026

pal = xcosPal("NodeMCU HIL");
blocks = ["NODEMCU_CLK", "NODEMCU_ADC", "NODEMCU_ENC", "NODEMCU_DI", ..
          "NODEMCU_DAC", "NODEMCU_DO", "NODEMCU_GEN", "NODEMCU_PARAM", "NODEMCU_COMM"];
for b = blocks
    pal = xcosPalAddBlock(pal, b);
end
xcosPalAdd(pal);
clear pal blocks b;
