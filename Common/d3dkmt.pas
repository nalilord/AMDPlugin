unit d3dkmt;

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Generics.Collections, d3dkmthk;

type
  TD3DKMTNodeEngine = record
    Id: Cardinal;
    Typ: DXGK_ENGINE_TYPE;
    Name: String;
    LastTime: Int64;
    LastQPC: Int64;
    UsagePercent: Double;
    procedure ApplySample(ARunningTime, AQPC, AQPCFrequency: Int64);
    function MatchesType(AEngineType: DXGK_ENGINE_TYPE): Boolean;
  end;

  TD3DKMTStatistics = class
  private
    FDeviceName: String;
    FInitialized: Boolean;
    FOpenAdapter: D3DKMT_OPENADAPTERFROMDEVICENAME;
    FSegments: Cardinal;
    FNodeCount: Cardinal;
    FMemoryUsage: UInt64;
    FSharedLimit: UInt64;
    FDedicatedLimit: UInt64;
    FSharedUsage: UInt64;
    FDedicatedUsage: UInt64;
    FNodeEngines: TDictionary<Cardinal,TD3DKMTNodeEngine>;
    FNodeMetadataFailures: Cardinal;
    FQPCFreq: Int64;
  protected
    procedure Initialize;
    procedure Finalize;
  public
    constructor Create(ADevicePNP: String);
    destructor Destroy; override;
    procedure Update;
    function GetEngineUsage(AEngineType: DXGK_ENGINE_TYPE): Double;
    property MemoryUsage: UInt64 read FMemoryUsage;
    property SharedLimit: UInt64 read FSharedLimit;
    property DedicatedLimit: UInt64 read FDedicatedLimit;
    property SharedUsage: UInt64 read FSharedUsage;
    property DedicatedUsage: UInt64 read FDedicatedUsage;
    property NodeCount: Cardinal read FNodeCount;
    property NodeMetadataFailures: Cardinal read FNodeMetadataFailures;
    property NodeEngines: TDictionary<Cardinal,TD3DKMTNodeEngine> read FNodeEngines;
  end;

implementation

uses
  System.Math, System.StrUtils;

{ Global }

const
  TDXGKEngineTypeName: Array[DXGK_ENGINE_TYPE] of String = ('Other', '3D', 'Video Decode', 'Video Encode', 'Video Processing', 'Scene Assembly', 'Copy', 'Overlay', 'Crypto', 'Video Codec', '');

procedure TD3DKMTNodeEngine.ApplySample(ARunningTime, AQPC, AQPCFrequency: Int64);
const
  HNS_PER_SEC = 10000000;
var
  ElapsedHNS: Double;
begin
  UsagePercent:=0;
  // The driver counter is cumulative, so the first sample only sets a baseline.
  if (LastQPC <> 0) AND (AQPC > LastQPC) AND (ARunningTime >= LastTime) then
  begin
    ElapsedHNS:=((AQPC - LastQPC) / AQPCFrequency) * HNS_PER_SEC;
    UsagePercent:=Min(100.0, ((ARunningTime - LastTime) / ElapsedHNS) * 100.0);
  end;
  LastTime:=ARunningTime;
  LastQPC:=AQPC;
end;

function TD3DKMTNodeEngine.MatchesType(AEngineType: DXGK_ENGINE_TYPE): Boolean;
var
  LabelText: String;
begin
  if Typ = AEngineType then
    Exit(True);
  if (Typ <> DXGK_ENGINE_TYPE_OTHER) OR
     NOT (AEngineType IN [DXGK_ENGINE_TYPE_VIDEO_ENCODE, DXGK_ENGINE_TYPE_VIDEO_CODEC]) then
    Exit(False);

  // Some AMD drivers describe their video engine only in the friendly name.
  LabelText:=TDXGKEngineTypeName[AEngineType];
  Result:=SameText(LabelText, Name) OR StartsText(LabelText + ' ', Name);
end;

{ TD3DKMTStatistics }

constructor TD3DKMTStatistics.Create(ADevicePNP: String);
begin
  inherited Create;

  FDeviceName:='\\?\' + StringReplace(ADevicePNP, '\', '#', [rfReplaceAll, rfIgnoreCase]) + '#{1CA05180-A699-450A-9A0C-DE4FBE3DDD89}';

  FNodeEngines:=TDictionary<Cardinal,TD3DKMTNodeEngine>.Create;

  if not QueryPerformanceFrequency(FQPCFreq) then
    raise Exception.Create('QueryPerformanceFrequency failed');

  Initialize;
end;

destructor TD3DKMTStatistics.Destroy;
begin
  Finalize;
  FreeAndNil(FNodeEngines);
  inherited Destroy;
end;

procedure TD3DKMTStatistics.Finalize;
var
  CloseAdapter: D3DKMT_CLOSEADAPTER;
begin
  if FInitialized then
  begin
    CloseAdapter.hAdapter:=FOpenAdapter.hAdapter;
    D3DKMTCloseAdapter(CloseAdapter);
    FInitialized:=False;
  end;
end;

procedure TD3DKMTStatistics.Initialize;
var
  I: Integer;
  QueryStats: D3DKMT_QUERYSTATISTICS;
  QueryAdapterInfo: D3DKMT_QUERYADAPTERINFO;
  SegmentInfo: D3DKMT_SEGMENTSIZEINFO;
  NodeMetaData: D3DKMT_NODEMETADATA;
  Engine: TD3DKMTNodeEngine;
begin
  FInitialized:=True;

  ZeroMemory(@FOpenAdapter, SizeOf(FOpenAdapter));
  FOpenAdapter.pDeviceName:=PChar(FDeviceName);

  if Succeeded(D3DKMTOpenAdapterFromDeviceName(FOpenAdapter)) then
  begin
    ZeroMemory(@QueryStats, SizeOf(QueryStats));
    QueryStats.Typ:=D3DKMT_QUERYSTATISTICS_ADAPTER;
    QueryStats.AdapterLuid:=FOpenAdapter.AdapterLuid;

    if Succeeded(D3DKMTQueryStatistics(QueryStats)) then
    begin
      FSegments:=QueryStats.QueryResult.AdapterInformation.NbSegments;
      FNodeCount:=QueryStats.QueryResult.AdapterInformation.NodeCount;

      // Query nodes
      FNodeMetadataFailures:=0;
      for I:=0 to Integer(FNodeCount) - 1 do
      begin
        // NodeCount is authoritative. Metadata only supplies the type/name,
        // so a driver metadata failure must not remove an otherwise valid node.
        Engine:=Default(TD3DKMTNodeEngine);
        Engine.Id:=I;
        Engine.Typ:=DXGK_ENGINE_TYPE_OTHER;
        Engine.Name:=Format('Node %d', [I]);

        ZeroMemory(@QueryAdapterInfo, SizeOf(QueryAdapterInfo));
        ZeroMemory(@NodeMetaData, SizeOf(NodeMetaData));

        QueryAdapterInfo.hAdapter:=FOpenAdapter.hAdapter;
        QueryAdapterInfo.aType:=KMTQAITYPE_NODEMETADATA;
        QueryAdapterInfo.pPrivateDriverData:=@NodeMetaData;
        QueryAdapterInfo.PrivateDriverDataSize:=SizeOf(NodeMetaData);

        NodeMetaData.NodeOrdinalAndAdapterIndex:=(0 SHL 16) OR I;

        if Succeeded(D3DKMTQueryAdapterInfo(QueryAdapterInfo)) then
        begin
          Engine.Typ:=NodeMetaData.NodeData.EngineType;
          Engine.Name:=IfThen(Trim(String(NodeMetaData.NodeData.FriendlyName)) = '', Format('%s %d', [TDXGKEngineTypeName[NodeMetaData.NodeData.EngineType], I]), String(NodeMetaData.NodeData.FriendlyName));
        end else
          Inc(FNodeMetadataFailures);

        FNodeEngines.Add(I, Engine);
      end;

      // Query segment size
      ZeroMemory(@QueryAdapterInfo, SizeOf(QueryAdapterInfo));
      ZeroMemory(@SegmentInfo, SizeOf(SegmentInfo));

      QueryAdapterInfo.hAdapter:=FOpenAdapter.hAdapter;
      QueryAdapterInfo.aType:=KMTQAITYPE_GETSEGMENTSIZE;
      QueryAdapterInfo.pPrivateDriverData:=@SegmentInfo;
      QueryAdapterInfo.PrivateDriverDataSize:=SizeOf(SegmentInfo);

      if Succeeded(D3DKMTQueryAdapterInfo(QueryAdapterInfo)) then
      begin
        FDedicatedLimit:=SegmentInfo.DedicatedVideoMemorySize;
        FSharedLimit:=SegmentInfo.SharedSystemMemorySize;
      end;
    end else
      Finalize;
  end else
    Finalize;
end;

procedure TD3DKMTStatistics.Update;
var
  I: Integer;
  QueryStats: D3DKMT_QUERYSTATISTICS;
  BytesCommitted: UInt64;
  Engine: TD3DKMTNodeEngine;
  NowQPC: Int64;
begin
  FMemoryUsage:=0;
  FSharedUsage:=0;
  FDedicatedUsage:=0;

  if FInitialized then
  begin
    for I:=0 to FSegments - 1 do
    begin
      ZeroMemory(@QueryStats, SizeOf(QueryStats));
      QueryStats.Typ:=D3DKMT_QUERYSTATISTICS_SEGMENT;
      QueryStats.AdapterLuid:=FOpenAdapter.AdapterLuid;
      QueryStats.QuerySegment.SegmentId:=I;

      if Succeeded(D3DKMTQueryStatistics(QueryStats)) then
      begin
        Inc(FMemoryUsage, QueryStats.QueryResult.SegmentInformation.BytesResident);

        BytesCommitted:=QueryStats.QueryResult.SegmentInformation.BytesResident;
        if QueryStats.QueryResult.SegmentInformation.Aperture <> 0 then
          Inc(FSharedUsage, BytesCommitted)
        else
          Inc(FDedicatedUsage, BytesCommitted);
      end;
    end;

    QueryPerformanceCounter(NowQPC);

    for I in FNodeEngines.Keys do
    begin
      Engine:=FNodeEngines[I];

      ZeroMemory(@QueryStats, SizeOf(QueryStats));
      QueryStats.Typ:=D3DKMT_QUERYSTATISTICS_NODE;
      QueryStats.AdapterLuid:=FOpenAdapter.AdapterLuid;
      QueryStats.QueryNode.NodeId:=Engine.Id;

      if Succeeded(D3DKMTQueryStatistics(QueryStats)) then
      begin
        Engine.ApplySample(QueryStats.QueryResult.NodeInformation.GlobalInformation.RunningTime.QuadPart, NowQPC, FQPCFreq);

        FNodeEngines[I]:=Engine;
      end;
    end;
  end;
end;

function TD3DKMTStatistics.GetEngineUsage(AEngineType: DXGK_ENGINE_TYPE): Double;
var
  Engine: TD3DKMTNodeEngine;
begin
  Result:=0;
  for Engine in FNodeEngines.Values do
    if Engine.MatchesType(AEngineType) then
      Result:=Max(Result, Engine.UsagePercent);
end;

end.

