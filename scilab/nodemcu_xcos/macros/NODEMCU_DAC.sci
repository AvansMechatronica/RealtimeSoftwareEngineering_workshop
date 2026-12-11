// NODEMCU_DAC.sci
//
// Xcos interface function: analoge uitgangen van het RTSW-board
// (2x MCP4922, -10..+10 V). De ingang wordt begrensd op het bereik; bij het
// einde van de simulatie/run gaan de kanalen naar 0 V.
//
// Revision: V0.1 (opzet)
// Modified: 11-12-2026

function [x, y, typ] = NODEMCU_DAC(job, arg1, arg2)
    x = []; y = []; typ = [];
    select job
    case "set" then
        x = arg1;
        graphics = arg1.graphics;
        exprs    = graphics.exprs;
        model    = arg1.model;
        while %t do
            [ok, channels, exprs] = scicos_getvalue( ..
                ["NodeMCU DAC (MCP4922)"; "Bereik -10..+10 V"], ..
                ["Kanalen (vector, 0..3)"], ..
                list("vec", -1), exprs);
            if ~ok then
                break
            end
            channels = round(channels(:));
            if or(channels < 0 | channels > 3) | size(channels, "*") == 0 then
                block_parameter_error(msprintf("Kanalen: %s", sci2exp(channels')), ..
                    "Elk kanaal moet in [0, 3] liggen.");
                ok = %f;
            end
            if ok then
                n = size(channels, "*");
                [model, graphics, ok] = set_io(model, graphics, ..
                    list([n, 1], 1), list(), 1, []);
            end
            if ok then
                model.ipar = channels;
                graphics.exprs = exprs;
                x.graphics = graphics;
                x.model = model;
                break
            end
        end

    case "define" then
        channels = 0;
        model = scicos_model();
        model.sim       = list("nodemcu_dac", 4);
        model.in        = 1;
        model.in2       = 1;
        model.intyp     = 1;
        model.out       = [];
        model.evtin     = 1;
        model.ipar      = channels;
        model.blocktype = "d";
        model.dep_ut    = [%t %f];

        exprs = sci2exp(channels);
        gr_i = [];
        x = standard_define([3 2], model, exprs, gr_i);
        x.graphics.style = "blockWithLabel;displayedLabel=DAC<BR>ch %s";
    end
endfunction
