% Wichtig, bevor in VS neues build, diese Befehle ausführen:
% clear smu; terminate(dotnetenv);

% Commands
% clear smu
% smu = B2901A_Adapter();
% smu.getDeviceInfo(); clear smu
% smu.turnOutputOn()
% smu.turnOutputOff()
% smu.setRemoteSense(true)  % 4-Leitermessung
% smu.setRemoteSense(0)     % 2-Leitermessung aktiv

% smu.checkErrors()                   % Sollte zeigen: 0 | "No error"
% smu.triggerTestErrors()             % B2901A piept / zeigt Error
% smu.checkErrors()                   % Zeigt Tabelle mit -113 und -104!
% smu.checkErrors()                   % Fehlerspeicher im Gerät ist danach wieder leer -> 0 | "No error"

% smu.setVoltageConstant(1.5, 0.2, false);  % nur konfigurieren, Ausgang bleibt noch aus
% smu.measureVoltage

% smu.setCurrentConstant(0.1, 3, false);  % nur konfigurieren, Ausgang bleibt noch aus
% smu.measureCurrent

% r = smu.measureResistance(0.1, 3)  % Widerstandsmessung bei einem
% Teststrom von 0.1 A und einer Spannnungsbegrenzung von 3 V

% m1 = smu.measureAtVoltage(1.0, 0.15)  % Voltage = 1.0 V, Current = 0.15 A
% Compliance = 0;
% m2 = smu.measureAtVoltage(1.0, 0.05)  % Voltage = 1.0 V, Current = 0.15 A
% Compliance = 1;

% Test 1: Normalbetrieb (Spannungs-Limit 3.0 V reicht locker für ~1.02 V)
% c1 = smu.measureAtCurrent(0.1, 3.0)
% Erwartet: Current ≈ 0.1000, Voltage ≈ 1.02, Resistance ≈ 10.2, Compliance = 0

% Test 2: Compliance greift (Spannungs-Limit 0.5 V ist zu niedrig für 0.1 A)
% c2 = smu.measureAtCurrent(0.1, 0.5)
% Erwartet: Voltage = 0.5000 (begrenzt!), Current ≈ 0.049, Resistance ≈ 10.2, Compliance = 1

% tbl = smu.listSweep([0.3, 0.6, 0.8], 0.5, StepInterval=0.2, Repetitions=2, StartDelay=1.0)

% tbl = smu.pulseListSweep([0.3, 0.6, 0.8], 0.5, PulseWidth=0.002, PulseGap=0.008, Repetitions=2)

% smu.setSourceMode("Voltage");

% 1) Einfache lineare Rampe: 0.2 V -> 1.0 V in 5 Stufen à 200 ms
% t1 = smu.stairCaseSweep(0.2, 1.0, 5, 0.5, StepInterval=0.2)

% 2) Hin- und Rückweg (Dreieck / Hysterese-Test) -> liefert 10 Zeilen!
% t2 = smu.stairCaseSweep(0.2, 1.0, 5, 0.5, StepInterval=0.2, Stair="Double")
% plot(t2.Time_s, t2.Voltage_V, 'o-'); grid on;

% 3) Logarithmische Rampe: 0.01 V -> 1.0 V (Dekaden-Test)
% t3 = smu.stairCaseSweep(0.01, 1.0, 5, 0.5, Sweep="Logarithmic", StepInterval=0.2)


classdef B2901A_Adapter < handle
    %B2901A_Adapter  Matlab Aapter class for Keysoght B2901A (.NET 8
    %driver)

    properties (GetAccess = public, SetAccess = private)
        Controller
    end

    methods (Access = public)
        function obj = B2901A_Adapter(resource)
            %B2901A_ADAPTER Construct an instance of this class
            %   Detailed explanation goes here
            arguments
                resource(1,1) string = "";
            end
            if dotnetenv().Status == "notloaded"
                dotnetenv("core");
            end
            classDir = fileparts(mfilename("fullpath"));
            binDir = fullfile(classDir, 'bin');
            NET.addAssembly(fullfile(binDir, 'Ivi.Visa.dll'));
            NET.addAssembly(fullfile(binDir, 'Keysight.Visa.dll'));
            NET.addAssembly(fullfile(binDir, 'classLibB2901.dll'));
            if strlength(resource) == 0
                obj.Controller = classLibB2901.B2901AController();
            else
                obj.Controller = classLibB2901.B2901AController(resource);
            end
        end

        function delete(obj)
            try
                if ~isempty(obj.Controller)
                    obj.Controller.Dispose();
                end
            catch ME
                warning("B2901A_Adapter:DisposeFailed", ...
                    "Dispose failed")
            end
            obj.Controller = [];
        end

        function idn = getDeviceInfo(obj)
            idn = string(obj.Controller.GetDeviceInfo()).strip();
        end

        function turnOutputOn(obj)
            obj.Controller.TurnOutputOn();
        end

        function turnOutputOff(obj)
            obj.Controller.TurnOutputOff();
        end

        function setRemoteSense(obj, enable)
            arguments
                obj 
                enable(1,1) logical 
            end
            obj.Controller.SetRemoteSense(enable);
        end

        function state = getRemoteSense(obj)
            state = logical(obj.Controller.GetRemoteSense());
        end

        function setSourceMode(obj, mode)
            arguments
                obj
                mode(1,1) string {mustBeMember(mode, ["Voltage", "Current", "voltage", "current"])}; 
            end
            if lower(mode) == "current"
                obj.Controller.SetSourceMode(classLibB2901.SourceMode.Current);
            else
                obj.Controller.SetSourceMode(classLibB2901.SourceMode.Voltage);
            end
        end

        function mode = getSourceMode(obj)
            mode = string(obj.Controller.GetSourceMode().ToString());
        end

        function triggerTestErrors(obj)
            obj.Controller.TriggerTestErrors();
        end

        function errTable = checkErrors(obj)
            netArray = obj.Controller.CheckErrors().ToArray();
            n = double(netArray.Length);
            ErrorCode = zeros(n, 1, "int32");
            Description = strings(n, 1);
            for k = 1:n
                item = netArray(k);
                ErrorCode(k) = int32(item.ErrorCode);
                Description(k) = string(item.Description);
            end
            errTable = table(ErrorCode, Description);
        end

        function setVoltageConstant(obj, voltage, currentLimit, outputOn)
            arguments
                obj 
                voltage (1,1) double
                currentLimit (1,1) double
                outputOn logical = false
            end
            obj.Controller.SetVoltageConstant(voltage, currentLimit, outputOn);
        end

        function setCurrentConstant(obj, current, voltageLimit, outputOn)
            arguments
                obj 
                current (1,1) double
                voltageLimit(1,1) double
                outputOn (1,1) logical = false
            end
            obj.Controller.SetCurrentConstant(current, voltageLimit, outputOn); % Testen
        end

        function v = measureVoltage(obj)
            v = double(obj.Controller.MeasureVoltage());
        end

        function v = measureCurrent(obj)
            v = double(obj.Controller.MeasureCurrent());
        end

        function r = measureResistance(obj, testCurrent, voltageLimit)
            arguments
                obj 
                testCurrent (1,1) double
                voltageLimit (1,1) double
            end
            r = double(obj.Controller.MeasureResistance(testCurrent, voltageLimit));
        end

        function result = measureAtVoltage(obj, voltage, currentLimit)
            arguments
                obj 
                voltage (1,1) double 
                currentLimit (1,1) double
            end
            m = obj.Controller.MeasureAtVoltage(voltage, currentLimit);
            result = struct("Voltage", double(m.Voltage), ...
                            "Current", double(m.Current), ...
                            "Resistance", double(m.Voltage) / double(m.Current), ...
                            "Compliance", logical(m.Compliance));
        end

        function result = measureAtCurrent(obj, current, voltageLimit)
            arguments
                obj 
                current (1,1) double
                voltageLimit (1,1) double
            end
            m = obj.Controller.MeasureAtCurrent(current, voltageLimit);
            result = struct("Voltage", double(m.Voltage), ...
                            "Current", double(m.Current), ...
                            "Resistance", double(m.Voltage) / double(m.Current), ...
                            "Compliance", logical(m.Compliance));
        end

        % Profil:  Treppe (DC): Jede Stufe aus sourceValues bleibt 
        % durchgehend für StepInterval stehen und springt direkt auf die 
        % nächste Stufe 
        function tbl = listSweep(obj, sourceValues, protection, options)
            arguments
                obj 
                sourceValues (1,:) double {mustBeNonempty} 
                protection  (1,1) double {mustBePositive}  % x > 0
                options.StepInterval (1,1) double {mustBePositive} = 0.005
                options.AcquireDelay (1,1) double {mustBeNonnegative} = 0.0005  % x >= 0
                options.Repetitions (1,1) int32 {mustBePositive} = 1
                options.StartDelay (1,1) double {mustBeNonnegative} = 0
            end
            cfg = classLibB2901.ListSweepMeasurementConfig();
            cfg.SourceValues = sourceValues;
            cfg.Protection = protection;
            cfg.StepInterval = options.StepInterval;
            cfg.AcquireDelay = options.AcquireDelay;
            cfg.Repetitions = int32(options.Repetitions);
            cfg.StartDelay = options.StartDelay;
            res = obj.Controller.ListSweepMeasurement(cfg);
            tbl = B2901A_Adapter.toSweepTable(res);
        end

        % Profil: Pulse: Jeder Wert aus sourceValues blitzt nur für 
        % PulseWidth auf und fällt danach für PulseGap wieder auf 0 zurück,
        % bevor der nächste Puls kommt.
        function tbl = pulseListSweep(obj, sourceValues, protection, options)
            arguments
                obj 
                sourceValues (1,:) double {mustBeNonempty}
                protection (1,1) double {mustBePositive}
                options.PulseWidth (1,1) double {mustBeInRange(options.PulseWidth, 50e-6, 2.0)} = 0.001
                options.PulseGap (1,1) double {mustBeNonnegative} = 0.004
                options.AcquireDelay (1,1) double {mustBeNonnegative} = 0.0005
                options.Repetitions (1,1) int32 {mustBeInteger, mustBePositive} = 1
                options.StartDelay (1,1) double {mustBeNonnegative} = 0
            end
            cfg = classLibB2901.PulseListSweepMeasurementConfig();
            cfg.SourceValues = sourceValues;
            cfg.Protection = protection;
            cfg.PulseWidth = options.PulseWidth;
            cfg.PulseGap = options.PulseGap;
            cfg.AcquireDelay = options.AcquireDelay;
            cfg.Repetitions = options.Repetitions;
            cfg.StartDelay = options.StartDelay;
            res = obj.Controller.PulseListSweepMeasurement(cfg);
            tbl = B2901A_Adapter.toSweepTable(res);
        end

        % Profil: staircaseSweep (automatische Treppe), aber das Gerät 
        % berechnet die Points Stufen zwischen Start und Stop selbst 
        % (linear oder logarithmisch, einfach oder vor-und-zurück Double)
        function tbl = stairCaseSweep(obj, startVal, stopVal, points, protection, options)
            arguments
                obj 
                startVal (1,1) double
                stopVal (1,1) double
                points (1,1) int32 {mustBeInteger, mustBeGreaterThanOrEqual(points, 2)}
                protection (1,1) double {mustBePositive}
                options.StepInterval (1,1) double {mustBePositive} = 0.005;
                options.Sweep (1,1) string {mustBeMember(options.Sweep, ["Linear", "Logarithmic"])} = "Linear"
                options.Stair (1,1) string {mustBeMember(options.Stair, ["Single", "Double"])} = "Single"
                options.AcquireDelay (1,1) double {mustBeNonnegative} = 0.0005
                options.Repetitions (1,1) int32 {mustBeInteger, mustBePositive} = 1
                options.StartDelay (1,1) double {mustBeNonnegative} = 0
            end
            cfg = classLibB2901.StaircaseSweepMeasurementConfig();
            cfg.Start = startVal;
            cfg.Stop = stopVal;
            cfg.Points = points;
            cfg.Protection = protection;
            cfg.StepInterval = options.StepInterval;
            cfg.Sweep = classLibB2901.SweepMode.(options.Sweep);
            cfg.Stair = classLibB2901.StairMode.(options.Stair);
            cfg.AcquireDelay = options.AcquireDelay;
            cfg.Repetitions = options.Repetitions;
            cfg.StartDelay = options.StartDelay;
            res = obj.Controller.StaircaseSweepMeasurement(cfg);
            tbl = B2901A_Adapter.toSweepTable(res);
        end

        function setExternalTrigger(obj, pin, options)
            arguments
                obj 
                pin (1,1) int32 {mustBeInRange(pin, 1, 14)}
                options.Edge (1,1) string {mustBeMember(options.Edge, ["Falling", "Rising"])} = "Falling"
                options.WaitTimeout (1,1) double {mustBeInRange(options.WaitTimeout, 0.001, 3600)} = 60
            end
            edgeEnum = classLibB2901.TriggerEdge.(options.Edge);
            obj.Controller.SetExternalTrigger(pin, edgeEnum, options.WaitTimeout);
        end

        function disableExternalTrigger(obj)
            obj.Controller.DisableExternalTrigger();
        end

    end

    methods (Access = private, Static)
        function tbl = toSweepTable(res)
            Time = double(res.Times).';
            Voltage = double(res.Voltages).';
            Current = double(res.Currents).';
            Resistance = Voltage ./ Current;
            tbl = table(Time, Voltage, Current, Resistance);
            tbl.Properties.VariableUnits = {'s', 'V', 'A', 'Ohm'};
        end
    end

end