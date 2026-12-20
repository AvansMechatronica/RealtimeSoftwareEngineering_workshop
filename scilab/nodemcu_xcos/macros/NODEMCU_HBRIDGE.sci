// NODEMCU_HBRIDGE.sci
//
// Xcos interface function: motor in twee richtingen via een H-brug op de
// digitale uitgangen van het RTSW-board.
//   type 1: EN, IN1, IN2 (L298N): PWM op EN, richting op IN1/IN2
//   type 2: IN1, IN2     (IBT-4): PWM op IN1 (vooruit) of IN2 (achteruit)
//   type 3: RPWM, LPWM, EN (IBT-2, BTS7960): PWM op RPWM (vooruit) of LPWM
//           (achteruit); EN (R_EN en L_EN samen) hoog zolang het model draait
//   bit 0..5 -> GPIO 25, 26, 27, 14, 12, 13 (J9 pin 1, 6, 2, 7, 3, 8)
// snelheid = ingang / (waarde voor 100 %), begrensd op -maximum..+maximum; het
// teken is de draairichting. Bij het einde van de run gaan alle uitgangen van
// de brug laag (veilige toestand).
//
// Revision: V0.2
// Modified: 20-12-2026

function [x, y, typ] = NODEMCU_HBRIDGE(job, arg1, arg2)
    x = []; y = []; typ = [];
    select job
    case "set" then
        x = arg1;
        graphics = arg1.graphics;
        exprs    = graphics.exprs;
        model    = arg1.model;
        while %t do
            [ok, typ_br, bits, fullscale, freq, maxduty, exprs] = scicos_getvalue( ..
                ["NodeMCU H-brug (motor in twee richtingen)"; ..
                 "Type 1 = L298N, bits [EN IN1 IN2]; type 2 = IBT-4, bits [IN1 IN2]"; ..
                 "Type 3 = IBT-2 (BTS7960), bits [RPWM LPWM EN]"; ..
                 "bit 0..5 = J9 pin 1, 6, 2, 7, 3, 8"], ..
                ["Type (1, 2 of 3)"; "Bits (vector, 0..5)"; "Ingangswaarde voor 100 %"; ..
                 "PWM-frequentie [Hz] (10..40000)"; "Maximale duty cycle (0..1)"], ..
                list("vec", 1, "vec", -1, "vec", 1, "vec", 1, "vec", 1), exprs);
            if ~ok then
                break
            end
            bits = round(bits(:));
            nbits = [3 2 3];
            if and(typ_br <> [1 2 3]) then
                block_parameter_error(msprintf("Type: %g", typ_br), ..
                    "Kies 1 (L298N), 2 (IBT-4) of 3 (IBT-2).");
                ok = %f;
            elseif size(bits, "*") <> nbits(typ_br) then
                block_parameter_error(msprintf("Bits: %s", sci2exp(bits')), ..
                    "Type 1 heeft drie bits nodig [EN IN1 IN2], type 2 twee [IN1 IN2], type 3 drie [RPWM LPWM EN].");
                ok = %f;
            elseif or(bits < 0 | bits > 5) then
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
                [model, graphics, ok] = set_io(model, graphics, ..
                    list([1, 1], 1), list(), 1, []);
            end
            if ok then
                model.ipar = [typ_br; bits];
                model.rpar = [fullscale; freq; maxduty];
                graphics.exprs = exprs;
                x.graphics = graphics;
                x.model = model;
                break
            end
        end

    case "define" then
        typ_br = 1; bits = [0; 1; 2]; fullscale = 1; freq = 1000; maxduty = 1;
        model = scicos_model();
        model.sim       = list("nodemcu_hbridge", 4);
        model.in        = 1;
        model.in2       = 1;
        model.intyp     = 1;
        model.out       = [];
        model.evtin     = 1;
        model.ipar      = [typ_br; bits];
        model.rpar      = [fullscale; freq; maxduty];
        model.blocktype = "d";
        model.dep_ut    = [%t %f];

        exprs = [string(typ_br); "[0 1 2]"; string(fullscale); string(freq); string(maxduty)];
        gr_i = [];
        x = standard_define([3 2], model, exprs, gr_i);
        x.graphics.style = "blockWithLabel;displayedLabel=H-brug %s<BR>%s";
    end
endfunction
