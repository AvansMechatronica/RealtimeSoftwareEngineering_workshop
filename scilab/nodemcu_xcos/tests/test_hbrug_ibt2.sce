// test_hbrug_ibt2.sce
//
// Test van een IBT-2-module (BTS7960) met een motor (NODEMCU_HBRIDGE, type 3).
//
//   snelheid = zwaai * sinus + snelheid, begrensd op -1..+1
//
//   scope 1: de ingestelde snelheid, 1 = 100 %, het teken is de draairichting
//
// De motor staat stil bij de start. Live:
//   nodemcu_set("snelheid", 0.3)   vaste snelheid, -1..+1
//   nodemcu_set("zwaai", 0.5)      langzaam heen en weer, tot 50 %
// Simuleren op de pc: zet in de context zwaai_start = 1, anders blijft de lijn 0.
//
// J9: pin 7 -> RPWM (bit 3), pin 3 -> LPWM (bit 4), pin 8 -> R_EN en L_EN
// (bit 5), pin 5 -> GND. VCC van de IBT-2 op 5 V (bijv. J7 pin 5).
// Bij snelheid 0 remt de motor; na het stoppen gaat EN laag en loopt hij uit.
// Geef de motor een eigen voeding en zet max_duty in de context lager als die
// voeding hoger is dan de motorspanning.
//
// Gebruik: exec nodemcu_loader.sce; daarna exec dit script. Zie README.md.

if ~exists("NODEMCU_PWM") then
    error("Laad eerst de bibliotheek: exec(""<pad>/scilab/nodemcu_xcos/nodemcu_loader.sce"", -1)");
end
here = get_absolute_file_path("test_hbrug_ibt2.sce");
exec(fullfile(here, "..", "examples", "nodemcu_voorbeeld_lib.sci"), -1);
exec(fullfile(here, "nodemcu_test_lib.sci"), -1);

scs_m = nmt_hbridge_test(3, [3 4 5], "Test NODEMCU_HBRIDGE: IBT-2");

f = fullfile(here, "test_hbrug_ibt2.zcos");
nmv_finish(scs_m, f);
xcos(f);
