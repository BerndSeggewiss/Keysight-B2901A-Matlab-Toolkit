
% Beschr.: 200 Punkte hoch, 200 Punkte runter, 50 ms pro Stufe (20 s Gesamtdauer)

addpath(fullfile(fileparts(mfilename("fullpath")), ".."));
smu = B2901A_Adapter();
smu.setRemoteSense(true);   % 4-Leiter aktivieren (falls 4 Kabel gesteckt sind)
% Limit 0.105 A statt 0.5 A -> nutzt den viel feineren 100-mA-Messbereich!
tFlat = smu.stairCaseSweep(0.05, 1.0, 200, 0.105, StepInterval=0.05, Stair="Double");
% Echter differentieller Widerstand aus Geradensteigung (frei von Nullpunkt-Offset)
p = polyfit(tFlat.Current(1:200), tFlat.Voltage(1:200), 1);
R_true = p(1);
figure;
subplot(2,1,1);
plot(tFlat.Time, tFlat.Voltage, '-', 'LineWidth', 1.5);
ylabel('Spannung [V]'); title('Flache Dreiecksrampe (Hin- und Rückweg)'); grid on;
subplot(2,1,2);
plot(tFlat.Voltage(1:200),   tFlat.Resistance(1:200),   'b.-', ...
     tFlat.Voltage(201:end), tFlat.Resistance(201:end), 'r.-');
yline(R_true, 'k--', sprintf('dV/dI = %.4f \\Omega', R_true), 'LineWidth', 1.2);
ylim([R_true - 0.1, R_true + 0.1]);   % Sinnvolle Skala (+/- 0.1 Ohm statt Mikro-Zoom!)
xlabel('Spannung [V]'); ylabel('Widerstand [\Omega]');
legend('Hochlauf', 'Rücklauf', 'Steigung (offsetfrei)', 'Location', 'best');
title('Widerstandsverlauf / thermische Hysterese'); grid on;
