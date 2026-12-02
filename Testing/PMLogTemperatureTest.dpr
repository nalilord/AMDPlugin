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

procedure CheckSensor(Sensor: ADLSensorType; Value: Integer; Supported: Boolean);
begin
  if (Adapter.PMLogSensorSupported[Sensor] <> Supported) or
     (Adapter.PMLogSensorValue[Sensor] <> Value) then
    raise Exception.CreateFmt('Unexpected sensor %d reading (expected %d, supported=%s)',
      [Ord(Sensor), Value, BoolToStr(Supported, True)]);
end;

begin
  Reader:=TTestADL.Create;
  Adapter:=TADLAdapter.Create;
  try
    SetSensor(PMLOG_TEMPERATURE_CPU, 87);
    SetSensor(PMLOG_CLK_CPUCLK, 3403);
    SetSensor(PMLOG_TEMPERATURE_SOC, 62);
    SetSensor(PMLOG_CLK_SOCCLK, 1028);
    SetSensor(PMLOG_TEMPERATURE_GFX, 69);
    CheckSample(69, 0, True, False);
    CheckSensor(PMLOG_TEMPERATURE_CPU, 87, True);
    CheckSensor(PMLOG_CLK_CPUCLK, 3403, True);
    CheckSensor(PMLOG_TEMPERATURE_SOC, 62, True);
    CheckSensor(PMLOG_CLK_SOCCLK, 1028, True);
    SetSensor(PMLOG_TEMPERATURE_GFX, 80);
    SetSensor(PMLOG_TEMPERATURE_CPU, 81);
    SetSensor(PMLOG_CLK_CPUCLK, 2608);
    SetSensor(PMLOG_TEMPERATURE_SOC, 59);
    SetSensor(PMLOG_CLK_SOCCLK, 0);
    CheckSample(80, 0, True, False);
    CheckSensor(PMLOG_TEMPERATURE_CPU, 81, True);
    CheckSensor(PMLOG_CLK_CPUCLK, 2608, True);
    CheckSensor(PMLOG_TEMPERATURE_SOC, 59, True);
    CheckSensor(PMLOG_CLK_SOCCLK, 0, True);
    Sample.sensors[Ord(PMLOG_CLK_SOCCLK)].supported:=0;
    Sample.sensors[Ord(PMLOG_CLK_SOCCLK)].value:=400;
    SetSensor(PMLOG_TEMPERATURE_HOTSPOT, 91);
    CheckSample(80, 91, True, True);
    CheckSensor(PMLOG_CLK_SOCCLK, 0, False);
    SetSensor(PMLOG_TEMPERATURE_EDGE, 71);
    CheckSample(71, 91, True, True);
    FillChar(Sample, SizeOf(Sample), 0);
    SetSensor(PMLOG_TEMPERATURE_CPU, 65);
    CheckSample(65, 0, True, False);
    CheckSensor(PMLOG_TEMPERATURE_CPU, 65, True);
    Reader.ClearPMLogData(Adapter);
    if Adapter.PMLogSupported then
      raise Exception.Create('PMLog should be unavailable after a failed sample');
    CheckSensor(PMLOG_TEMPERATURE_CPU, 0, False);
    FillChar(Sample, SizeOf(Sample), 0);
    SetSensor(PMLOG_TEMPERATURE_HOTSPOT, 0);
    CheckSample(0, 0, False, True);
    FillChar(Sample, SizeOf(Sample), 0);
    CheckSample(0, 0, False, False);
    SetSensor(PMLOG_FAN_RPM, 1400);
    Reader.ApplyPMLogData(Adapter, Sample);
    if not Adapter.HasFanRPM or (Adapter.FanRPM <> 1400) then
      raise Exception.Create('Expected a reported fan speed');
    SetSensor(PMLOG_FAN_RPM, 0);
    Reader.ApplyPMLogData(Adapter, Sample);
    if not Adapter.HasFanRPM or (Adapter.FanRPM <> 0) then
      raise Exception.Create('Expected a supported fan stopped at zero RPM');
    Sample.sensors[Ord(PMLOG_FAN_RPM)].supported:=0;
    Sample.sensors[Ord(PMLOG_FAN_RPM)].value:=1400;
    Reader.ApplyPMLogData(Adapter, Sample);
    if Adapter.HasFanRPM or (Adapter.FanRPM <> 0) then
      raise Exception.Create('An unavailable fan should not report an RPM');
    Writeln('PMLog temperature, APU sensor and fan samples passed.');
  finally
    Adapter.Free;
    Reader.Free;
  end;
end.
