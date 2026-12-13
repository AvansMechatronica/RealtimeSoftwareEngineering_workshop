// NODEMCU_CLK.sci
//
// Xcos interface function: de externe klokgenerator als activatiebron.
//
// Op het target (ESP32) is dit GEEN rekenblok. Klokbron 0: de klok hangt aan
// een digitale ingang en elke flank geeft een hardware-interrupt. Klokbron 1:
// een hardware-timer van de ESP32 geeft een interrupt met precies de periode. De ISR geeft
// een semafoor vrij en de modeltaak voert één stap van het gegenereerde model
// uit (zie target/esp32/src/main.cpp). De parameters "ingangsbit" en "flank"
// worden door nodemcu_prepare_target() naar nodemcu_target_config.h
// geschreven.
//
// Op de pc (simulatie) gedraagt het blok zich als een periodieke klok met de
// opgegeven nominale periode, zodat hetzelfde diagram ook zonder board
// simuleert. Intern is het een superblock met een SampleCLK.
//
// Revision: V0.1 (opzet)
// Modified: 11-12-2026

function [x, y, typ] = NODEMCU_CLK(job, arg1, arg2)
    x = []; y = []; typ = [];
    select job
    case "set" then
        x = arg1;
        graphics = arg1.graphics;
        exprs    = graphics.exprs;
        model    = arg1.model;
        if size(exprs, "*") < 4 then
            exprs = [exprs(:); "0"];    // oudere diagrammen: klokbron = ingang
        end
        while %t do
            [ok, period, dibit, edge, source, exprs] = scicos_getvalue( ..
                ["NodeMCU klok-interrupt"; ..
                 "Klokbron 0: digitale ingang (bijv. klokgenerator J6 -> J11)"; ..
                 "Klokbron 1: interne timer van de ESP32 met precies deze periode"; ..
                 "Simulatie op de pc: periodieke klok met deze periode"], ..
                ["Periode [s]"; ..
                 "Ingangsbit klok (0..5 = J11 pin 1,6,2,7,3,8; bij klokbron 0)"; ..
                 "Flank (1 = stijgend, 0 = dalend; bij klokbron 0)"; ..
                 "Klokbron (0 = digitale ingang, 1 = interne timer)"], ..
                list("vec", 1, "vec", 1, "vec", 1, "vec", 1), exprs);
            if ~ok then
                break
            end
            if period <= 0 then
                block_parameter_error(msprintf("Periode: %g", period), ..
                    "Moet groter dan 0 zijn.");
                ok = %f;
            elseif and(source <> [0 1]) then
                block_parameter_error(msprintf("Klokbron: %d", source), ..
                    "Kies 0 (digitale ingang) of 1 (interne timer).");
                ok = %f;
            elseif source == 1 & period < 1e-5 then
                block_parameter_error(msprintf("Periode: %g", period), ..
                    "De interne timer gaat niet sneller dan 10 us (100 kHz).");
                ok = %f;
            elseif dibit < 0 | dibit > 5 then
                block_parameter_error(msprintf("Ingangsbit: %d", dibit), ..
                    "Moet in [0, 5] liggen.");
                ok = %f;
            end
            if ok then
                // SampleCLK in de interne diagram bijwerken
                diagram = model.rpar;
                clk = diagram.objs(1);
                clk.graphics.exprs = [sci2exp(period); "0"];
                clk.model.rpar = [period; 0];
                diagram.objs(1) = clk;
                model.rpar = diagram;
                // ipar = 1 markeert het blok als "gemaskeerde" superblock:
                // dan evalueert Xcos de parameters (met de context) via deze
                // functie. De klokinstellingen staan in opar en worden alleen
                // gelezen door nodemcu_prepare_target().
                model.ipar = 1;
                model.opar = list([round(dibit); bool2s(edge <> 0); round(source)]);
                graphics.exprs = exprs;
                x.graphics = graphics;
                x.model = model;
                break
            end
        end

    case "define" then
        period = 0.001;   // 1 kHz, gelijk aan de ControlLoop-voorbeelden
        dibit  = 0;
        edge   = 1;
        source = 0;       // 0 = digitale ingang, 1 = interne timer

        clk = SampleCLK("define");
        clk.graphics.exprs = [sci2exp(period); "0"];
        clk.model.rpar     = [period; 0];
        clk.graphics.orig  = [0, 0];
        clk.graphics.sz    = [40, 40];
        clk.graphics.peout = 3;

        out = CLKOUTV_f("define");
        out.graphics.orig  = [10, -60];
        out.graphics.sz    = [20, 20];
        out.graphics.pein  = 3;
        out.model.ipar     = 1;

        lnk = scicos_link(xx=[20; 20], yy=[-5; -40], ct=[5, -1], ..
                          from=[1, 1, 0], to=[2, 1, 1]);

        diagram = scicos_diagram();
        diagram.objs(1) = clk;
        diagram.objs(2) = out;
        diagram.objs(3) = lnk;

        model = scicos_model();
        model.sim       = "csuper";
        model.evtout    = 1;
        model.rpar      = diagram;
        model.ipar      = 1;                        // gemaskeerde superblock
        model.opar      = list([dibit; edge; source]);
        model.blocktype = "h";
        model.dep_ut    = [%f %f];

        exprs = [string(period); string(dibit); string(edge); string(source)];
        gr_i = [];
        x = standard_define([2 2], model, exprs, gr_i);
        x.graphics.style = "blockWithLabel;displayedLabel=CLK<BR>T = %1$s s";
    end
endfunction
