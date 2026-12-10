% Test: Externer Trigger an DIO Pin 13 startet 4-Leiter-ListSweep
function testExternalTriggerPin13()
    addpath(fullfile(fileparts(mfilename("fullpath")), ".."));
    smu = B2901A_Adapter();
    smu.setRemoteSense(true);   % 4-Leiter (4w im Display)
    smu.setSourceMode("Current");
    smu.setExternalTrigger(13, Edge="Falling", WaitTimeout=30.0);
    disp("Waiting for trigger (Falling on Pin 13 ...");
    tbl = smu.listSweep([0.05, 0.1, 0.15], 3.0, StepInterval=0.1);
    disp("Trigger - Measure...")
    disp(tbl);
end
