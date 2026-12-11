// NODEMCU_PARAM.sci
//
// Xcos interface function: live instelbare parameter.
//
// Op het board kun je de waarde tijdens het draaien veranderen:
//   - vanuit Scilab met nodemcu_set("Kp", 0.5) of de schuifregelaars van
//     nodemcu_live();
//   - in de seriële monitor met "set Kp 0.5".
// De waarde wordt altijd begrensd op [min, max]. In de simulatie op de pc is
// het gewoon de beginwaarde.
//
// Modus 0: constante, y = p (met activatie-ingang)
// Modus 1: versterking, y = p * u (erft de activatie van de ingang)
//
// Revision: V0.1
// Modified: 11-12-2026

function [x, y, typ] = NODEMCU_PARAM(job, arg1, arg2)
    x = []; y = []; typ = [];
    select job
    case "set" then
        x = arg1;
        graphics = arg1.graphics;
        exprs    = graphics.exprs;
        model    = arg1.model;
        while %t do
            [ok, name, init, pmin, pmax, mode, exprs] = scicos_getvalue( ..
                ["NodeMCU live parameter"; ..
                 "Op het board live te veranderen met nodemcu_set / nodemcu_live"; ..
                 "Modus 0: constante y = p,  modus 1: versterking y = p*u"], ..
                ["Naam (letters, cijfers, _; max. 15 tekens)"; "Beginwaarde"; ..
                 "Minimum"; "Maximum"; "Modus (0 = constante, 1 = versterking)"], ..
                list("str", 1, "vec", 1, "vec", 1, "vec", 1, "vec", 1), exprs);
            if ~ok then
                break
            end
            name = stripblanks(name);
            if name == "" | length(name) > 15 | ..
               ~isempty(strindex(name, [" ", "-", "+", "*", "/", "."])) then
                block_parameter_error(msprintf("Naam: ""%s""", name), ..
                    "Gebruik 1 tot 15 letters, cijfers of _.");
                ok = %f;
            elseif pmin > pmax then
                block_parameter_error(msprintf("Minimum %g > maximum %g", pmin, pmax), ..
                    "Minimum moet kleiner zijn dan maximum.");
                ok = %f;
            elseif and(mode <> [0 1]) then
                block_parameter_error(msprintf("Modus: %d", mode), "Kies 0 of 1.");
                ok = %f;
            end
            if ok then
                if mode == 1 then
                    [model, graphics, ok] = set_io(model, graphics, list([-1, -2], 1), ..
                                                   list([-1, -2], 1), [], []);
                    model.dep_ut = [%t %f];
                else
                    [model, graphics, ok] = set_io(model, graphics, list(), ..
                                                   list([1, 1], 1), 1, []);
                    model.dep_ut = [%f %f];
                end
            end
            if ok then
                model.ipar = [mode; length(name); ascii(name)'];
                model.rpar = [init; pmin; pmax];
                graphics.exprs = exprs;
                x.graphics = graphics;
                x.model = model;
                break
            end
        end

    case "define" then
        name = "p1"; init = 1; pmin = 0; pmax = 10; mode = 0;
        model = scicos_model();
        model.sim       = list("nodemcu_param", 4);
        model.in        = [];
        model.out       = 1;
        model.out2      = 1;
        model.outtyp    = 1;
        model.evtin     = 1;
        model.ipar      = [mode; length(name); ascii(name)'];
        model.rpar      = [init; pmin; pmax];
        model.blocktype = "c";
        model.dep_ut    = [%f %f];

        exprs = [name; string(init); string(pmin); string(pmax); string(mode)];
        gr_i = [];
        x = standard_define([3 2], model, exprs, gr_i);
        x.graphics.style = "blockWithLabel;displayedLabel=PARAM<BR>%s";
    end
endfunction
