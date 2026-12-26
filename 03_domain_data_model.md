# ドメインデータ構造図（スナップショットモデル）

- **対応 R / F**：`R-1, R-2, R-7` / `F-1.1〜1.3, F-2.1〜2.3, F-7.5`
- **テーマ**：`NotchMonitorCore` が保持する監視データモデル（値型）の構成と包含関係
- **図法の選定理由**：`SystemSnapshot` を頂点とする値型モデルの包含関係および欠損を表す Optional フィールドを正確に共有するため、`classDiagram` を選定。
- **粒度**：ドメインデータ型（struct / enum）とフィールド単位

```mermaid
classDiagram
    class SystemSnapshot {
        +Date timestamp
        +ResourceMetrics resources
        +Array~ProcessEntry~ topCpuProcesses
        +Array~ProcessEntry~ topMemProcesses
        +SensorMetrics sensors
        +SelfMetrics selfLoad
    }

    class ResourceMetrics {
        +Double cpuTotal
        +Double cpuUser
        +Double cpuSystem
        +Array~Double~ cpuCores
        +Int performanceCoreCount
        +Double? gpuUsage
        +Double memoryUsedRatio
        +MemoryPressure memoryPressure
        +Double swapUsedBytes
        +Double diskReadBps
        +Double diskWriteBps
        +Double? diskUsedBytes
        +Double? diskTotalBytes
        +Double netInBps
        +Double netOutBps
        +String? networkInterface
        +TimeInterval? uptimeSeconds
        +Double? temperatureMax
        +Double? batteryPercent
        +Bool isCharging
    }

    class MemoryPressure {
        <<enumeration>>
        normal
        warning
        critical
    }

    class ProcessEntry {
        +Int32 pid
        +String name
        +Double cpuPercent
        +Double memoryBytes
    }

    class SensorMetrics {
        +Vector3? accelerometer
        +Vector3? gyroscope
        +Double? ambientLightLux
        +Double? screenBrightness
        +Double? hingeAngleDeg
    }

    class Vector3 {
        +Double x
        +Double y
        +Double z
    }

    class SelfMetrics {
        +Double cpuPercent
        +Double memoryBytes
    }

    SystemSnapshot "1" *-- "1" ResourceMetrics : リソース指標を保持
    SystemSnapshot "1" *-- "0..10" ProcessEntry : CPU上位5件・MEM上位5件を保持
    SystemSnapshot "1" *-- "1" SensorMetrics : 物理・環境センサー値を保持
    SystemSnapshot "1" *-- "1" SelfMetrics : 自アプリ負荷を保持
    ResourceMetrics "1" --> "1" MemoryPressure : メモリ圧迫度を参照
    SensorMetrics "1" *-- "0..2" Vector3 : 加速度・ジャイロ3軸値を保持
```
