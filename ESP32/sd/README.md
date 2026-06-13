# SDSPI 硬件测试 Demo 说明

本工程用于验证开发板通过 SPI 模式访问 SD 卡的硬件连通性、FAT 文件系统挂载能力，以及从 SD 卡读取 `assets.bin` 中 EAF 表情资源的实际吞吐。它不是通用的 SD 卡读写样例，不会创建、修改、删除或格式化 SD 卡文件。

当前默认测试路径是 `emote API only`：挂载 SD 卡后，通过 `esp_emote_expression` 的资源接口读取 `/sdcard/assets.bin`，解析其中的 `index.json`，再逐个把 `.eaf` 文件拷贝到内存并打印耗时和速度。

## 测试对象

- SD 卡 SPI 总线初始化是否正常。
- SD 卡是否能被识别并打印卡信息。
- FAT 文件系统是否能挂载到 `/sdcard`。
- 默认资源文件 `/sdcard/assets.bin` 是否存在且格式正确。
- `assets.bin` 内的 `index.json` 是否能解析出表情资源列表。
- 每个 `.eaf` 资源是否能从 SD 卡拷贝到内存。
- 读取耗时、单文件速度和总平均速度是否满足预期。

## 默认硬件连接

`sdkconfig.defaults` 针对 AI-CAR-MAIN-V3.0.0 / ESP32-S3 默认使用以下 SDSPI 引脚：

| SD 卡引脚 | SPI 信号 | ESP32-S3 GPIO |
| --- | --- | --- |
| CMD | MOSI | GPIO1 |
| D0 | MISO | GPIO3 |
| CLK | SCK | GPIO2 |
| D3 / SD_CS | CS | GPIO47 |

默认 SD SPI 频率为 `20000 kHz`。如果硬件布线、SD 卡或转接板在高频下不稳定，优先降低 `CONFIG_EXAMPLE_SD_FREQ_KHZ`，例如使用 `20000` 或 `26000`。

代码会对 MOSI、MISO、CLK、CS 开启内部上拉，并提高 MOSI、CLK、CS 输出驱动能力。内部上拉只适合作为辅助，实际硬件仍建议按 SD 卡 SPI 模式要求配置外部上拉、电源和走线。

## 资源文件要求

默认要求 SD 卡根目录存在：

```text
/assets.bin
```

挂载后固件访问路径为：

```text
/sdcard/assets.bin
```

`assets.bin` 需要是 emote/mmap assets 格式，至少包含：

- `index.json`
- `index.json` 中 `emoji_collection` 引用的 `.eaf` 文件

`index.json` 每个表情条目优先读取 `file` 字段，如果没有 `file`，再读取 `eaf` 字段；只有文件名后缀为 `.eaf` 的资源会参与测速。

## 测试模式

在 `idf.py menuconfig` 中进入 `SD SPI EAF Benchmark Configuration`，通过 `EAF benchmark read method` 选择测试模式。

| 模式 | 配置项 | 测试内容 | 用途 |
| --- | --- | --- | --- |
| emote API only | `CONFIG_EXAMPLE_READ_METHOD_EMOTE` | 通过 `emote_get_asset_data_by_name()` 和 `emote_acquire_data()` 读取 `.eaf` | 默认模式，贴近业务代码真实读资源路径 |
| direct SD fread only | `CONFIG_EXAMPLE_READ_METHOD_DIRECT` | 直接解析 `assets.bin` 文件表，通过 `fseek/fread` 读取 `.eaf` 数据区 | 排除 emote 查询和封装开销，用于对比 FAT 文件读取性能 |
| run both | `CONFIG_EXAMPLE_READ_METHOD_BOTH` | 同一次启动中先跑 emote 路径，再跑 direct 路径 | 对比业务读路径和直接 FAT 读路径差异 |
| raw sdmmc_read_sectors only | `CONFIG_EXAMPLE_READ_METHOD_RAW_SECTORS` | 不挂载 FATFS，直接连续调用 `sdmmc_read_sectors()` 读原始扇区 | 验证 SD SPI 物理链路/驱动层吞吐上限 |

注意：`raw sdmmc_read_sectors only` 不读取 `assets.bin`，也不验证 FAT 文件系统和 EAF 资源，只做顺序扇区读取测速。

## 默认配置

关键默认值来自 `sdkconfig.defaults`：

| 配置项 | 默认值 | 说明 |
| --- | --- | --- |
| `CONFIG_EXAMPLE_READ_METHOD_EMOTE` | `y` | 默认使用 emote API 业务路径 |
| `CONFIG_EXAMPLE_ASSETS_PATH` | `"/sdcard/assets.bin"` | SD 卡上的资源文件路径 |
| `CONFIG_EXAMPLE_SD_FREQ_KHZ` | `20000` | SD SPI 数据传输频率 |
| `CONFIG_EXAMPLE_MAX_TRANSFER_SIZE` | `400000` | SPI 总线最大传输尺寸 |
| `CONFIG_EXAMPLE_BETWEEN_READ_DELAY_MS` | `20` | 每个 `.eaf` 读取之间的延时 |
| `CONFIG_EXAMPLE_RAW_READ_START_SECTOR` | `0` | raw 模式起始扇区 |
| `CONFIG_EXAMPLE_RAW_READ_SIZE_MB` | `64` | raw 模式读取总量 |
| `CONFIG_EXAMPLE_RAW_READ_CHUNK_SECTORS` | `128` | raw 模式每次读取扇区数，512 字节扇区下为 64 KB |
| `CONFIG_EXAMPLE_INIT_WAVESHARE_AMOLED_2_06_PMIC` | `n` | 默认不初始化 Waveshare AXP2101 PMIC |

如果使用 Waveshare ESP32-S3-Touch-AMOLED-2.06，并且 SD 卡供电依赖板载 AXP2101，可开启 `CONFIG_EXAMPLE_INIT_WAVESHARE_AMOLED_2_06_PMIC`，并确认 PMIC I2C 引脚配置正确。其他板卡不要开启该选项。

## 测试逻辑

### 1. 板级准备

启动后先调用 `init_waveshare_amoled_2_06_pmic()`。默认 PMIC 初始化关闭，函数直接返回成功；如果开启 PMIC 初始化但失败，固件只打印 warning 并继续执行 SD 卡测试。

### 2. SD 卡初始化

非 raw 模式调用 `mount_sdcard()`：

1. 打印当前 MOSI、MISO、CLK、CS 和 SD SPI 频率。
2. 设置 SD SPI 相关 GPIO 上拉和驱动能力。
3. 初始化 SDSPI 总线。
4. 使用 `esp_vfs_fat_sdspi_mount()` 将 SD 卡挂载到 `/sdcard`。
5. 打印 SD 卡名称、类型、速度和容量。

挂载配置中 `format_if_mount_failed = false`，所以挂载失败时不会格式化 SD 卡。

raw 模式调用 `init_sdcard_raw()`：

1. 初始化同一组 SDSPI 引脚和总线。
2. 调用 `sdspi_host_init()`、`sdspi_host_init_device()` 和 `sdmmc_card_init()`。
3. 不挂载 FATFS，直接获得 `sdmmc_card_t` 供扇区读取测试使用。

### 3. emote API 默认测试流程

默认模式的核心流程如下：

1. 初始化一个最小化 `emote_handle`，分辨率和 buffer 都设为最低需求，不做屏幕显示。
2. 检查 `CONFIG_EXAMPLE_ASSETS_PATH` 指向的 `assets.bin` 是否存在。
3. 通过 `emote_mount_assets()` 挂载资源包。
4. 通过 `emote_get_asset_data_by_name()` 查找 `index.json`。
5. 通过 `emote_acquire_data()` 将 `index.json` 拷贝到内存。
6. 用 cJSON 解析 `emoji_collection` 数组。
7. 按数组顺序读取每个 `.eaf`：
   - 通过文件名在 `assets.bin` 文件表中查找资源引用和大小。
   - 用 `esp_timer_get_time()` 开始计时。
   - 调用 `emote_acquire_data()` 触发实际 SD 读取并拷贝到内存。
   - 结束计时，打印单文件大小、耗时和速度。
   - 释放当前资源 buffer。
8. 汇总所有成功读取的 `.eaf`，打印总字节数、总耗时、平均速度和剩余堆内存。

emote 路径测到的是业务代码实际使用的资源读取链路，包含 emote/mmap assets 查询和拷贝接口带来的开销。

### 4. direct fread 测试流程

direct 模式会复用 FATFS 挂载结果，但绕过 emote API：

1. 使用 `fopen(CONFIG_EXAMPLE_ASSETS_PATH, "rb")` 打开 `assets.bin`。
2. 从固定偏移读取资源包头：
   - offset `0`：文件数量
   - offset `4`：checksum
   - offset `8`：资源表长度
   - offset `12`：资源表
3. 校验资源数量和资源表长度。
4. 按资源表顺序扫描所有条目，只处理后缀为 `.eaf` 的文件。
5. 对每个 `.eaf`：
   - 根据 `data_base_offset + asset_offset` 定位数据区。
   - 优先分配 PSRAM buffer，失败则退回普通 8-bit heap。
   - 用 `fseek/fread` 以最大 64 KB 分块读入内存。
   - 打印单文件大小、偏移、耗时和速度。
6. 打印 direct 路径总读取结果。

direct 路径适合判断性能瓶颈是否来自 emote 封装层。如果 direct 明显快于 emote，说明资源查询/拷贝封装有额外开销；如果两者接近，瓶颈更可能在 SD 卡、SPI 总线、FATFS 或内存拷贝。

### 5. raw sector 测试流程

raw 模式不挂载文件系统，直接做连续扇区读取：

1. 根据 SD 卡扇区大小计算要读取的扇区数。
2. 从 `CONFIG_EXAMPLE_RAW_READ_START_SECTOR` 开始读取。
3. 总读取量由 `CONFIG_EXAMPLE_RAW_READ_SIZE_MB` 控制。
4. 每次读取扇区数由 `CONFIG_EXAMPLE_RAW_READ_CHUNK_SECTORS` 控制，并受 `CONFIG_EXAMPLE_MAX_TRANSFER_SIZE` 限制。
5. 读取结束后打印调用次数、总字节数、总耗时和速度。

raw 模式用于测 SD SPI 驱动和硬件链路的顺序读取能力。它不代表业务读取速度，因为它没有 FATFS、`assets.bin` 解析、文件 seek 或 emote 资源拷贝开销。

## 手动测试方法

在本目录执行：

```sh
idf.py set-target esp32s3
idf.py build flash monitor
```

如果需要修改测试模式或引脚：

```sh
idf.py menuconfig
```

进入：

```text
SD SPI EAF Benchmark Configuration
```

推荐测试步骤：

1. 将 SD 卡格式化为 FAT/FAT32。
2. 将 `assets.bin` 放到 SD 卡根目录。
3. 插入 SD 卡并上电。
4. 使用默认 emote 模式运行一次，确认业务读资源链路正常。
5. 切换到 `run both`，比较 emote 和 direct 平均速度。
6. 如需判断硬件链路上限，切换到 `raw sdmmc_read_sectors only` 单独测试。
7. 如遇初始化失败或读速异常，分别用 `20000`、`26000`、`40000` kHz 复测。

## 结果判断

### emote 模式通过标准

串口日志应至少包含以下信息：

```text
SD SPI pins: MOSI=1, MISO=3, CLK=2, CS=47, freq=20000 kHz
Mounting SD card at /sdcard
Name: ...
Type: ...
Speed: ...
Size: ...
Mounting emote assets: /sdcard/assets.bin (...)
Found ... emoji entries in index.json
#1 name=... file=... size=... bytes time=... ms speed=... KB/s
EAF benchmark done: copied=.../... total=... bytes time=... ms avg_speed=... KB/s
Heap: free=... largest=...
SD card unmounted
```

判断重点：

- SD 卡能识别并挂载。
- `assets.bin` 能找到。
- `index.json` 能解析。
- `copied` 数量大于 0。
- 没有 `Benchmark finished with errors`。
- 单文件和平均速度符合当前硬件预期。

### direct 模式通过标准

串口日志应包含：

```text
[direct] assets=/sdcard/assets.bin file_size=... stored_files=... table_len=...
[direct] #1 file=... offset=... size=... bytes time=... ms speed=... KB/s
[direct] EAF benchmark done: copied=... total=... bytes time=... ms avg_speed=... KB/s
```

判断重点：

- `assets.bin` 资源表长度校验通过。
- `.eaf` 文件能按偏移直接读取。
- `copied` 数量大于 0。

### raw 模式通过标准

串口日志应包含：

```text
Raw SD SPI pins: MOSI=1, MISO=3, CLK=2, CS=47, freq=20000 kHz
[raw] pure sdmmc_read_sectors benchmark: start=... total_sectors=... chunk_sectors=...
[raw] sdmmc_read_sectors done: calls=... bytes=... time=... ms speed=... KB/s
Raw SD card deinitialized
```

判断重点：

- `sdmmc_card_init()` 成功。
- 连续扇区读取没有报错。
- raw 速度可作为硬件链路和驱动层吞吐上限参考。

## 常见问题

### `Failed to mount SD card`

可能原因：

- SD 卡不是 FAT/FAT32。
- SD 卡未插好或供电不足。
- MOSI/MISO/CLK/CS 引脚配置和硬件不一致。
- 缺少外部上拉或走线质量不足。
- SPI 频率过高。

处理方法：

- 确认 SD 卡格式和 `assets.bin` 路径。
- 检查引脚表和原理图。
- 降低 `CONFIG_EXAMPLE_SD_FREQ_KHZ`。
- 检查 SD 卡座、电源和上拉电阻。

### `Assets file not found`

默认固件查找 `/sdcard/assets.bin`。请确认文件在 SD 卡根目录，或者修改 `CONFIG_EXAMPLE_ASSETS_PATH`。

### `Failed to parse index.json`

说明 `assets.bin` 中存在 `index.json`，但内容不是预期 JSON 格式，或没有 `emoji_collection` 数组。需要重新生成资源包。

### `.eaf` 读取失败或 copied 为 0

可能是 `index.json` 中的文件名和 `assets.bin` 文件表不一致，或者表情条目没有 `file`/`eaf` 字段。检查资源包生成流程。

### 速度偏低

建议按以下顺序排查：

1. 用 raw 模式测 `sdmmc_read_sectors()` 上限。
2. 用 direct 模式测 FATFS 直接读文件速度。
3. 用 emote 模式测业务路径速度。
4. 对比三者差异，定位瓶颈在硬件链路、FATFS 文件读取还是 emote 资源接口。
5. 降低或提高 SD SPI 频率复测，确认是否存在频率不稳定导致的重试或降速。

## 自动化脚本说明

目录中的 `pytest_sdspi_card_example.py` 仍保留了 ESP-IDF 原 SDSPI 样例的旧日志匹配逻辑，例如 `Opening file /sdcard/hello.txt`、`File written`、`Card unmounted` 等。当前固件已经改为 `sdspi_eaf_bench` 资源读取测速，这个 pytest 脚本不能作为当前 demo 的有效验收标准，除非后续同步更新日志匹配规则。
