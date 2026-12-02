# AMDPlugin for Rainmeter

AMDPlugin reads Radeon temperatures, clocks, fan speed, memory use, and GPU engine activity on Windows. It works with discrete AMD GPUs and integrated Radeon graphics; the sensors available to a skin depend on the adapter and its driver.

**[Download 0.11 for 64-bit Rainmeter](https://github.com/nalilord/AMDPlugin/releases/tag/0.11)** · [Measure reference](#measure-reference) · [New in 0.11](#new-in-011) · [Build from source](#build-from-source)

## Install and try it

1. Download `AMDPlugin_x64.zip` from the release. Exit Rainmeter, then extract `AMDPlugin.dll` into `%APPDATA%\Rainmeter\Plugins\`. For a [portable installation](https://docs.rainmeter.net/manual/installing-rainmeter/), use the `Plugins` folder next to `Rainmeter.exe`.
2. In your Rainmeter `Skins` folder, create `Radeon\Radeon.ini` with the skin below.
3. Start Rainmeter and load `Radeon\Radeon.ini` from **Manage**. The skin shows the first active AMD adapter's temperature.

```ini
[Rainmeter]
Update=1000

[GPUEdge]
Measure=Plugin
Plugin=AMDPlugin.dll
AdapterID=0
MeasureID=TemperatureEdge

[TemperatureText]
Meter=String
MeasureName=GPUEdge
Text=Radeon: %1 °C
FontColor=255,255,255
SolidColor=32,32,32,255
AntiAlias=1
```

Set `AdapterID` on every plugin measure. It is the zero-based index in the test app's adapter dropdown, not the driver's internal ADL index. Use the measure IDs with the capitalization shown below.

## Find your sensors

Download `TestApp_x64.zip` from the same release and run the standalone test app. It does not need Rainmeter. Select the adapter, then check:

- **Temperatures:** the two values are **edge / hotspot**. For example, `54/N/A` means the driver exposed a temperature for `TemperatureEdge` but no hotspot for `Temperature`. A Rainmeter numeric measure returns `0` for the missing hotspot.
- **PMLog diagnostics:** the sensor list shows what the AMD driver actually reports. The plugin prefers ADL2 shared-memory PMLog, tries the legacy PMLog query next, and uses Overdrive readings where available. Overdrive being disabled does not by itself mean the GPU has no telemetry.
- **Engine list:** run the workload you want to monitor and watch which node changes. Use its index as `NodeEngine` with `NodeUsage` or `NodeName`. Node numbers are not portable across cards or drivers. Click in the diagnostics memo to pause its redraw while you scroll or copy.

## Measure reference

For video engine aliases, CPU and SoC sensors, and shared cooling, see [New in 0.11](#new-in-011).

### GPU and cooling

| Measure ID | Reading |
| --- | --- |
| `TemperatureEdge` | °C. With PMLog, each poll uses the first available temperature: edge, graphics, then CPU. |
| `Temperature` | °C. Hotspot with PMLog, core temperature on legacy Overdrive. |
| `Clock`, `MemoryClock` | GPU core and memory clock, in MHz. |
| `Voltage`, `Activity` | GPU core voltage (V) and activity (%), respectively. |
| `PerformanceLevel` | Legacy Overdrive performance state. PMLog does not supply this measure. |
| `PCIECurrentBusSpeed`, `PCIECurrentBusLanes`, `PCIEMaxBusLanes` | Current PCIe link speed, active lane count, and maximum lane count. |
| `FanSpeedRPM`, `FanSpeedPercent` | Driver-reported GPU fan speed. A zero can mean a stopped fan or no sensor. |
| `FanSpeedRPMMin`, `FanSpeedRPMMax` | Minimum is 0; maximum is driver-reported or estimated when available. |
| `FanSpeedPercentMin`, `FanSpeedPercentMax` | Fixed bounds of 0 and 100, not observed readings. |

### Memory

| Measure ID | Reading |
| --- | --- |
| `MemoryType`, `MemorySize` | Memory type string and dedicated memory size in bytes. On an APU this size is the reserved segment, not all the system RAM the GPU can use. |
| `MemoryUsage` | Total resident GPU memory in bytes. |
| `DedicatedUsage`, `DedicatedLimit` | Current dedicated memory use and capacity in bytes. |
| `SharedUsage`, `SharedLimit` | Current shared system memory use and capacity in bytes. |
| `MemoryBandwidth` | Static adapter bandwidth in MB/s, not live traffic. May be 0 if the driver does not report it. |

### Adapter and diagnostics

| Measure ID | Reading |
| --- | --- |
| `AdapterName`, `NumberOfAdapters` | Selected adapter's name and the number of active AMD adapters. |
| `DriverVersion`, `DriverDate` | Installed AMD driver version and date. |
| `BiosVersion`, `BiosDate`, `BiosPartNumber` | Video BIOS metadata. |
| `APIVersion` | Overdrive / PMLog API version, not the plugin release number. |
| `PMLogSupported`, `PMLogSharedMemorySupported` | PMLog telemetry active and shared-memory support detected, respectively (1 or 0). |
| `PMLogBackend` | 0 = none, 1 = legacy query, 2 = shared memory. |
| `NodeName`, `NodeUsage` | Windows GPU engine name and utilization (%). Both require a numeric `NodeEngine` in addition to `AdapterID` and a compatible WDDM driver. |

## New in 0.11

### Video engine aliases

Use `VideoCodecUsage` for a shared codec engine (encoding **or** decoding), or `VideoEncodeUsage` for a dedicated encoder. Both return the busiest matching node's utilization in percent. **Omit `NodeEngine`** so the skin does not depend on a particular node number.

```ini
[VideoCodec]
Measure=Plugin
Plugin=AMDPlugin.dll
AdapterID=0
MeasureID=VideoCodecUsage
```

On the tested Radeon 780M, the H.264 encoder used a node typed as `Other` but named `Video Codec 0`. The aliases recognize explicit video labels like this; they do not guess that a generic compute node is an encoder. A value of 0 can mean idle or no matching node. The first usage sample is also 0 while the counters establish a baseline. Use the test app and `NodeUsage` when the driver does not identify the engine.

### CPU and SoC

These are adapter-reported readings from the AMD display driver, not per-core CPU measurements. Ryzen Master is not required. Each availability measure returns 1 when the current PMLog sample contains the sensor, even when its value is zero.

| Reading | Unit | Availability |
| --- | --- | --- |
| `CPUTemperature` | °C | `CPUTemperatureSupported` |
| `CPUClock` | MHz | `CPUClockSupported` |
| `SoCTemperature` | °C | `SoCTemperatureSupported` |
| `SoCClock` | MHz | `SoCClockSupported` |

### Shared cooling on an APU

`AdapterType` reports 0 = unknown, 1 = discrete, or 2 = integrated. `FanSpeedRPMSupported` distinguishes a reported GPU fan speed (including 0 RPM) from a missing sensor. AMDPlugin does not read the motherboard fan.

If your skin already has a measured `CPUFanRPM` for the cooler shared by the CPU and GPU, define plugin measures named `GPUAdapterType`, `GPUFanRPM`, and `GPUFanRPMSupported` using `AdapterType`, `FanSpeedRPM`, and `FanSpeedRPMSupported` on the same adapter. Then select the reading:

```ini
[CoolingFanRPM]
Measure=Calc
Formula=(GPUFanRPMSupported ? GPUFanRPM : ((GPUAdapterType = 2) ? CPUFanRPM : -1))
```

Label the fallback **Shared fan**. Use `-1` for an unavailable CPU fan reading so a stopped fan can still report 0 RPM.

## Build from source

From the repository root in WSL, with Delphi and MSBuild installed on Windows:

```bash
./build-wsl-generic.sh Plugin/AMDPlugin.dproj Win64
./build-wsl-generic.sh Testing/AMDPluginTestApp.dproj Win64
```

Both outputs land in `Bin/Win64/`. Build and run the console regression tests from the same directory as the build script:

```bash
SOURCE_PATHS=Common ./build-wsl-generic.sh Testing/PMLogTemperatureTest.dpr Win64
./Bin/Win64/PMLogTemperatureTest.exe
SOURCE_PATHS=Common ./build-wsl-generic.sh Testing/D3DKMTUsageTest.dpr Win64
./Bin/Win64/D3DKMTUsageTest.exe
```

[License: GNU GPL v3](LICENSE)
