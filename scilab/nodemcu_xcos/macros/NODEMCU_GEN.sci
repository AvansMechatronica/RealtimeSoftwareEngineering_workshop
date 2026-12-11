// NODEMCU_GEN.sci
//
// Xcos interface function: signaalgenerator op de klok.
// Geeft sinus, blok, driehoek of zaagtand; de fase loopt per activatie op
// met f*T. T moet dus de periode van de klok zijn die het blok activeert
// (in de voorbeelden de contextvariabele T). Geen hardware: koppel de
// uitgang aan een NODEMCU_DAC om het signaal naar buiten te brengen.
//
// Revision: V0.1
// Modified: 11-12-2026

function [x, y, typ] = NODEMCU_GEN(job, arg1, arg2)
    x = []; y = []; typ = [];
    select job
    case "set" then
        x = arg1;
        graphics = arg1.graphics;
        exprs    = graphics.exprs;
        model    = arg1.model;
        while %t do
            [ok, shape, A, f, offset, phase, T, exprs] = scicos_getvalue( ..
                ["NodeMCU signaalgenerator"; ..
                 "Golfvorm: 1 = sinus, 2 = blok, 3 = driehoek, 4 = zaagtand"; ..
                 "T = periode van de klok die dit blok activeert"], ..
                ["Golfvorm (1..4)"; "Amplitude [V]"; "Frequentie [Hz]"; ..
                 "Offset [V]"; "Beginfase [graden]"; "Klokperiode T [s]"], ..
                list("vec", 1, "vec", 1, "vec", 1, "vec", 1, "vec", 1, "vec", 1), exprs);
            if ~ok then
                break
            end
            if and(shape <> [1 2 3 4]) then
                block_parameter_error(msprintf("Golfvorm: %d", shape), ..
                    "Kies 1 (sinus), 2 (blok), 3 (driehoek) of 4 (zaagtand).");
                ok = %f;
            elseif T <= 0 then
                block_parameter_error(msprintf("Klokperiode: %g", T), ..
                    "Moet groter dan 0 zijn.");
                ok = %f;
            elseif f < 0 then
                block_parameter_error(msprintf("Frequentie: %g", f), ..
                    "Moet 0 of groter zijn.");
                ok = %f;
            end
            if ok then
                model.ipar = round(shape);
                model.rpar = [A; f; offset; phase / 360; T];
                model.dstate = 0;
                graphics.exprs = exprs;
                x.graphics = graphics;
                x.model = model;
                break
            end
        end

    case "define" then
        shape = 1; A = 1; f = 1; offset = 0; phase = 0; T = 0.001;
        model = scicos_model();
        model.sim       = list("nodemcu_gen", 4);
        model.in        = [];
        model.out       = 1;
        model.out2      = 1;
        model.outtyp    = 1;
        model.evtin     = 1;
        model.ipar      = shape;
        model.rpar      = [A; f; offset; phase; T];
        model.dstate    = 0;
        model.blocktype = "d";
        model.dep_ut    = [%f %f];

        exprs = [string(shape); string(A); string(f); string(offset); string(phase); "T"];
        gr_i = [];
        x = standard_define([3 2], model, exprs, gr_i);
        x.graphics.style = "blockWithLabel;displayedLabel=GEN<BR>vorm %s";
    end
endfunction
