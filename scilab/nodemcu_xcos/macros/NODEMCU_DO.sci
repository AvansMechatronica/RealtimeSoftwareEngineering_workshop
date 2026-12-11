// NODEMCU_DO.sci
//
// Xcos interface function: digitale uitgangen van het RTSW-board.
//   bit 0..5 -> GPIO 25, 26, 27, 14, 12, 13 (zie dio_lib.h)
// Uitgang hoog als ingang > drempel. Bij het einde van de run gaan de
// bits laag (bijv. ESCON-enable uit).
//
// Revision: V0.1 (opzet)
// Modified: 11-12-2026

function [x, y, typ] = NODEMCU_DO(job, arg1, arg2)
    x = []; y = []; typ = [];
    select job
    case "set" then
        x = arg1;
        graphics = arg1.graphics;
        exprs    = graphics.exprs;
        model    = arg1.model;
        while %t do
            [ok, bits, threshold, exprs] = scicos_getvalue( ..
                ["NodeMCU digitale uitgang"; ..
                 "bit 0..5 = GPIO 25, 26, 27, 14, 12, 13"], ..
                ["Bits (vector, 0..5)"; "Drempel (ingang > drempel -> hoog)"], ..
                list("vec", -1, "vec", 1), exprs);
            if ~ok then
                break
            end
            bits = round(bits(:));
            if or(bits < 0 | bits > 5) | size(bits, "*") == 0 then
                block_parameter_error(msprintf("Bits: %s", sci2exp(bits')), ..
                    "Elke bit moet in [0, 5] liggen.");
                ok = %f;
            end
            if ok then
                n = size(bits, "*");
                [model, graphics, ok] = set_io(model, graphics, ..
                    list([n, 1], 1), list(), 1, []);
            end
            if ok then
                model.ipar = bits;
                model.rpar = threshold;
                graphics.exprs = exprs;
                x.graphics = graphics;
                x.model = model;
                break
            end
        end

    case "define" then
        bits = 0;
        threshold = 0.5;
        model = scicos_model();
        model.sim       = list("nodemcu_do", 4);
        model.in        = 1;
        model.in2       = 1;
        model.intyp     = 1;
        model.out       = [];
        model.evtin     = 1;
        model.ipar      = bits;
        model.rpar      = threshold;
        model.blocktype = "d";
        model.dep_ut    = [%t %f];

        exprs = [sci2exp(bits); string(threshold)];
        gr_i = [];
        x = standard_define([3 2], model, exprs, gr_i);
        x.graphics.style = "blockWithLabel;displayedLabel=DO<BR>bit %s";
    end
endfunction
