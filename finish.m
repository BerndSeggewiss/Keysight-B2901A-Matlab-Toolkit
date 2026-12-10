% finish.m wir beim Beenden von MAtlab automatisch ausgeführt
if evalin('base', 'exist(''smu'', ''var'')')
    evalin('base', 'try, delete(smu); catch, end; clear smu;');
end