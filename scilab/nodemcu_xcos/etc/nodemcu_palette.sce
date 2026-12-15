// nodemcu_palette.sce - maakt het palet "NodeMCU HIL" aan in Xcos
//
// TODO: eigen iconen in images/ (svg voor het blok, png/gif voor het palet)
// en die meegeven als 2e en 3e argument van xcosPalAddBlock.
//
// Revision: V0.1 (opzet)
// Modified: 11-12-2026

pal = xcosPal("NodeMCU HIL");
blocks = ["NODEMCU_CLK", "NODEMCU_ADC", "NODEMCU_ENC", "NODEMCU_DI", ..
          "NODEMCU_DAC", "NODEMCU_DO", "NODEMCU_PWM", "NODEMCU_HBRIDGE", "NODEMCU_GEN", ..
          "NODEMCU_PARAM", "NODEMCU_COMM"];
// Tweede keer laden in dezelfde sessie (bijv. na het laden via scilab.ini):
// eerst het oude palet en de iconen weghalen. xcosPalAddBlock weigert een
// icoon dat al in TMPDIR staat.
if or(isfile(TMPDIR + "/" + blocks + ".gif")) then
    try
        xcosPalDelete("NodeMCU HIL");
    catch
    end
    for b = blocks
        if isfile(TMPDIR + "/" + b + ".gif") then
            deletefile(TMPDIR + "/" + b + ".gif");
        end
    end
end
for b = blocks
    pal = xcosPalAddBlock(pal, b);
end
xcosPalAdd(pal);
clear pal blocks b;
