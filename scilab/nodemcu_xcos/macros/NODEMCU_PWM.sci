// NODEMCU_PWM.sci
//
// Xcos interface function: PWM op digitale uitgangen van het RTSW-board, één
// richting. Voor een lamp, of een motor in één richting via een MOSFET-module.
//   bit 0..5 -> GPIO 25, 26, 27, 14, 12, 13 (J9 pin 1, 6, 2, 7, 3, 8)
// duty cycle = ingang / (waarde voor 100 %), begrensd op 0..maximum. Bij het
// einde van de run gaan de uitgangen laag (veilige toestand).
//
// Revision: V0.1
// Modified: 15-12-2026

function [x, y, typ] = NODEMCU_PWM(job, arg1, arg2)
    x = []; y = []; typ = [];
    select job
    case "set" then
        x = arg1;
        graphics = arg1.graphics;
        exprs    = graphics.exprs;
        model    = arg1.model;
        while %t do
            [ok, bits, fullscale, freq, maxduty, exprs] = scicos_getvalue( ..
                ["NodeMCU PWM-uitgang (lamp, of motor in één richting)"; ..
                 "bit 0..5 = J9 pin 1, 6, 2, 7, 3, 8"], ..
                ["Bits (vector, 0..5)"; "Ingangswaarde voor 100 %"; ..
                 "PWM-frequentie [Hz] (10..40000)"; "Maximale duty cycle (0..1)"], ..
                list("vec", -1, "vec", 1, "vec", 1, "vec", 1), exprs);
            if ~ok then
                break
            end
            bits = round(bits(:));
            if or(bits < 0 | bits > 5) | size(bits, "*") == 0 then
                block_parameter_error(msprintf("Bits: %s", sci2exp(bits')), ..
                    "Elke bit moet in [0, 5] liggen.");
                ok = %f;
            elseif size(unique(bits), "*") <> size(bits, "*") then
                block_parameter_error(msprintf("Bits: %s", sci2exp(bits')), ..
                    "Elke bit mag maar één keer voorkomen.");
                ok = %f;
            elseif fullscale <= 0 then
                block_parameter_error(msprintf("Ingangswaarde voor 100 %%: %g", fullscale), ..
                    "Moet groter dan 0 zijn.");
                ok = %f;
            elseif freq < 10 | freq > 40000 then
                block_parameter_error(msprintf("PWM-frequentie: %g", freq), ..
                    "Moet in [10, 40000] Hz liggen.");
                ok = %f;
            elseif maxduty <= 0 | maxduty > 1 then
                block_parameter_error(msprintf("Maximale duty cycle: %g", maxduty), ..
                    "Moet groter dan 0 en hoogstens 1 zijn.");
                ok = %f;
            end
            if ok then
                n = size(bits, "*");
                [model, graphics, ok] = set_io(model, graphics, ..
                    list([n, 1], 1), list(), 1, []);
            end
            if ok then
                model.ipar = bits;
                model.rpar = [fullscale; freq; maxduty];
                graphics.exprs = exprs;
                x.graphics = graphics;
                x.model = model;
                break
            end
        end

    case "define" then
        bits = 5; fullscale = 1; freq = 1000; maxduty = 1;
        model = scicos_model();
        model.sim       = list("nodemcu_pwm", 4);
        model.in        = 1;
        model.in2       = 1;
        model.intyp     = 1;
        model.out       = [];
        model.evtin     = 1;
        model.ipar      = bits;
        model.rpar      = [fullscale; freq; maxduty];
        model.blocktype = "d";
        model.dep_ut    = [%t %f];

        exprs = [sci2exp(bits); string(fullscale); string(freq); string(maxduty)];
        gr_i = [];
        x = standard_define([3 2], model, exprs, gr_i);
        x.graphics.style = "blockWithLabel;displayedLabel=PWM<BR>bit %s";
    end
endfunction
