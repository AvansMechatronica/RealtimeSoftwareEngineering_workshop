// NODEMCU_ADC.sci
//
// Xcos interface function: analoge ingangen van het RTSW-board (MCP3208).
//   kanaal 0..3: -10..+10 V
//   kanaal 4..7:   0..2.5 V
//
// Het blok heeft een activatie-ingang; verbind die met de klok
// (NODEMCU_CLK) of, binnen de te genereren superblock, met de
// activatie-ingang van die superblock.
//
// Revision: V0.1 (opzet)
// Modified: 11-12-2026

function [x, y, typ] = NODEMCU_ADC(job, arg1, arg2)
    x = []; y = []; typ = [];
    select job
    case "set" then
        x = arg1;
        graphics = arg1.graphics;
        exprs    = graphics.exprs;
        model    = arg1.model;
        while %t do
            [ok, channels, exprs] = scicos_getvalue( ..
                ["NodeMCU ADC (MCP3208)"; ..
                 "Kanaal 0..3: -10..+10 V, kanaal 4..7: 0..2.5 V"], ..
                ["Kanalen (vector, 0..7)"], ..
                list("vec", -1), exprs);
            if ~ok then
                break
            end
            channels = round(channels(:));
            if or(channels < 0 | channels > 7) | size(channels, "*") == 0 then
                block_parameter_error(msprintf("Kanalen: %s", sci2exp(channels')), ..
                    "Elk kanaal moet in [0, 7] liggen.");
                ok = %f;
            end
            if ok then
                n = size(channels, "*");
                [model, graphics, ok] = set_io(model, graphics, list(), ..
                    list([n, 1], 1), 1, []);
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
        model.sim       = list("nodemcu_adc", 4);
        model.in        = [];
        model.out       = 1;
        model.out2      = 1;
        model.outtyp    = 1;
        model.evtin     = 1;
        model.ipar      = channels;
        model.blocktype = "d";
        model.dep_ut    = [%f %f];

        exprs = sci2exp(channels);
        gr_i = [];
        x = standard_define([3 2], model, exprs, gr_i);
        x.graphics.style = "blockWithLabel;displayedLabel=ADC<BR>ch %s";
    end
endfunction
