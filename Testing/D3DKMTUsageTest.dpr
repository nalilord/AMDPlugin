program D3DKMTUsageTest;

{$APPTYPE CONSOLE}

uses
  System.SysUtils, System.Math, d3dkmt, d3dkmthk;

var
  Engine: TD3DKMTNodeEngine;

procedure CheckUsage(ARunningTime, AQPC: Int64; AExpected: Double);
begin
  Engine.ApplySample(ARunningTime, AQPC, 10000000);
  if not SameValue(Engine.UsagePercent, AExpected) then
    raise Exception.CreateFmt('Expected %.2f%%, got %.2f%%', [AExpected, Engine.UsagePercent]);
end;

begin
  Engine:=Default(TD3DKMTNodeEngine);
  CheckUsage(1000000000, 10000000, 0);   // cumulative counter at startup
  CheckUsage(1002500000, 20000000, 25);
  CheckUsage(1002500000, 30000000, 0);  // idle
  CheckUsage(10, 40000000, 0);          // driver counter reset
  CheckUsage(5000010, 50000000, 50);
  CheckUsage(6000010, 50000000, 0);    // no elapsed time
  CheckUsage(18000010, 60000000, 100); // sampling skew

  Engine.Typ:=DXGK_ENGINE_TYPE_OTHER;
  Engine.Name:='Video Codec 0';
  if NOT Engine.MatchesType(DXGK_ENGINE_TYPE_VIDEO_CODEC) OR
     Engine.MatchesType(DXGK_ENGINE_TYPE_VIDEO_ENCODE) then
    raise Exception.Create('Video Codec must match its label without being reported as Video Encode');
  Engine.Name:='Compute 0';
  if Engine.MatchesType(DXGK_ENGINE_TYPE_VIDEO_CODEC) OR
     Engine.MatchesType(DXGK_ENGINE_TYPE_VIDEO_ENCODE) then
    raise Exception.Create('Compute engines must not be reported as video engines');
  Engine.Typ:=DXGK_ENGINE_TYPE_VIDEO_ENCODE;
  if NOT Engine.MatchesType(DXGK_ENGINE_TYPE_VIDEO_ENCODE) then
    raise Exception.Create('A dedicated Video Encode engine must match by type');
  Writeln('D3DKMT usage and video engine tests passed.');
end.
