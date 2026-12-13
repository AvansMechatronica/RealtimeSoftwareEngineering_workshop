// NODEMCU_DI.sci
//
// Xcos interface function: digitale ingangen van het RTSW-board.
//   bit 0..5 -> GPIO 36, 39, 34, 35, 32, 33 (zie dio_lib.h)
// Uitgang: 0 of 1 per bit.
//
// Revision: V0.1 (opzet)
// Modified: 11-12-2026

function [x, y, typ] = NODEMCU_DI(job, arg1, arg2)
    x = []; y = []; typ = [];
    select job
    case "set" then
        x = arg1;
        graphics = arg1.graphics;
        exprs    = graphics.exprs;
        model    = arg1.model;
        while %t do
            [ok, bits, exprs] = scicos_getvalue( ..
                ["NodeMCU digitale ingang"; ..
                 "bit 0..5 = J11 pin 1, 6, 2, 7, 3, 8 (gebufferd, 0-5 V)"], ..
                ["Bits (vector, 0..5)"], ..
                list("vec", -1), exprs);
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
                [model, graphics, ok] = set_io(model, graphics, list(), ..
                    list([n, 1], 1), 1, []);
            end
            if ok then
                model.ipar = bits;
                graphics.exprs = exprs;
                x.graphics = graphics;
                x.model = model;
                break
            end
        end

    case "define" then
        bits = 0;
        model = scicos_model();
        model.sim       = list("nodemcu_di", 4);
        model.in        = [];
        model.out       = 1;
        model.out2      = 1;
        model.outtyp    = 1;
        model.evtin     = 1;
        model.ipar      = bits;
        model.blocktype = "d";
        model.dep_ut    = [%f %f];

        exprs = sci2exp(bits);
        gr_i = [];
        x = standard_define([3 2], model, exprs, gr_i);
        x.graphics.style = "blockWithLabel;displayedLabel=DI<BR>bit %s";
    end
endfunction
