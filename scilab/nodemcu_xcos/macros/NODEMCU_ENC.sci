// NODEMCU_ENC.sci
//
// Xcos interface function: encoder-ingang via de LS7366R quadrature counter.
// Uitgang = telwaarde * schaalfactor.
//
// Let op: de telmodus (x1/x2/x4) wordt ingesteld in qc7366::Init()
// (workspace/libraries/qc_lib), standaard MODE_QC_1.
//
// Revision: V0.1 (opzet)
// Modified: 11-12-2026

function [x, y, typ] = NODEMCU_ENC(job, arg1, arg2)
    x = []; y = []; typ = [];
    select job
    case "set" then
        x = arg1;
        graphics = arg1.graphics;
        exprs    = graphics.exprs;
        model    = arg1.model;
        while %t do
            [ok, channel, scale, reset, exprs] = scicos_getvalue( ..
                ["NodeMCU encoder (LS7366R)"; ..
                 "Uitgang = telwaarde * schaalfactor"], ..
                ["Kanaal (0..1)"; "Schaalfactor"; "Teller op 0 bij start (1/0)"], ..
                list("vec", 1, "vec", 1, "vec", 1), exprs);
            if ~ok then
                break
            end
            if channel <> 0 & channel <> 1 then
                block_parameter_error(msprintf("Kanaal: %d", channel), ..
                    "Moet 0 of 1 zijn.");
                ok = %f;
            end
            if ok then
                model.ipar = [round(channel); bool2s(reset <> 0)];
                model.rpar = scale;
                graphics.exprs = exprs;
                x.graphics = graphics;
                x.model = model;
                break
            end
        end

    case "define" then
        channel = 0;
        scale   = 1;
        reset   = 1;
        model = scicos_model();
        model.sim       = list("nodemcu_enc", 4);
        model.in        = [];
        model.out       = 1;
        model.out2      = 1;
        model.outtyp    = 1;
        model.evtin     = 1;
        model.ipar      = [channel; reset];
        model.rpar      = scale;
        model.blocktype = "d";
        model.dep_ut    = [%f %f];

        exprs = [string(channel); string(scale); string(reset)];
        gr_i = [];
        x = standard_define([3 2], model, exprs, gr_i);
        x.graphics.style = "blockWithLabel;displayedLabel=ENC<BR>ch %s";
    end
endfunction
