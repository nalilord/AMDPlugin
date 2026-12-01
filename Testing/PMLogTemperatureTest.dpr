program PMLogTemperatureTest;

{$APPTYPE CONSOLE}

uses
  System.SysUtils, adl, adl_structures, adl_defines;

type
  TTestADL = class(TADL);

var
  Reader: TTestADL;
  Adapter: TADLAdapter;
  Sample: TADLPMLogDataOutput;

procedure SetSensor(Sensor: ADLSensorType; Temperature: Integer);
begin
  Sample.sensors[Ord(Sensor)].supported:=1;
  Sample.sensors[Ord(Sensor)].value:=Temperature;
end;

procedure CheckSample(Edge, Hotspot: Integer; HasEdge, HasHotspot: Boolean);
begin
  Reader.ApplyPMLogData(Adapter, Sample);
  if (Adapter.TempEdge <> Edge) or (Adapter.TempHotspot <> Hotspot) or
     (Adapter.HasTempEdge <> HasEdge) or (Adapter.HasTempHotspot <> HasHotspot) then
    raise Exception.CreateFmt('Unexpected temperature sample (expected %d/%d)', [Edge, Hotspot]);
end;

begin
  Reader:=TTestADL.Create;
  Adapter:=TADLAdapter.Create;
  try
    SetSensor(PMLOG_TEMPERATURE_CPU, 87);
    SetSensor(PMLOG_TEMPERATURE_GFX, 69);
    CheckSample(69, 0, True, False);
    SetSensor(PMLOG_TEMPERATURE_GFX, 80);
    CheckSample(80, 0, True, False);
    SetSensor(PMLOG_TEMPERATURE_HOTSPOT, 91);
    CheckSample(80, 91, True, True);
    SetSensor(PMLOG_TEMPERATURE_EDGE, 71);
    CheckSample(71, 91, True, True);
    FillChar(Sample, SizeOf(Sample), 0);
    SetSensor(PMLOG_TEMPERATURE_CPU, 65);
    CheckSample(65, 0, True, False);
    FillChar(Sample, SizeOf(Sample), 0);
    SetSensor(PMLOG_TEMPERATURE_HOTSPOT, 0);
    CheckSample(0, 0, False, True);
    FillChar(Sample, SizeOf(Sample), 0);
    CheckSample(0, 0, False, False);
    Writeln('PMLog temperature samples passed.');
  finally
    Adapter.Free;
    Reader.Free;
  end;
end.
