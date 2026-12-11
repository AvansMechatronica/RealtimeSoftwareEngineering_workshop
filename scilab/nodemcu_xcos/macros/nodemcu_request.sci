// nodemcu_request.sci
//
// Commando sturen en wachten op het antwoord (#param/#end/#error);
// scope-data die intussen binnenkomt wordt overgeslagen.
//
// Revision: V0.1
// Modified: 11-12-2026

function resp = nodemcu_request(cmd, until, timeout)
    if ~exists("timeout", "local") then
        timeout = 2;
    end
    nodemcu_send(cmd);
    resp = [];
    tic();
    while toc() < timeout
        ls = nodemcu_readlines(500);
        for i = 1:size(ls, "*")
            l = ls(i);
            if part(l, 1) == "#" then
                resp = [resp; l];
                for u = until
                    if part(l, 1:length(u)) == u then
                        return
                    end
                end
            end
        end
        sleep(10);
    end
    error(msprintf("nodemcu_request: geen antwoord op ""%s"" binnen %g s. Draait het model en de bridge?", cmd, timeout));
endfunction
