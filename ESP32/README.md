# ESP32 硬件测试固件使用说明

本目录用于给硬件测试工程师烧录和执行 ESP32-S3 硬件测试固件。测试电脑不需要安装 ESP-IDF。

## 目录说明

| 目录 | 测试项 | 说明文档 |
| --- | --- | --- |
| `4G` | ML307A-DSLN 4G 模块 | `4G/README.md` |
| `charge` | 充电板/电池 | `charge/README.md` |
| `lcd` | CO5300 屏幕 | `lcd/README.md` |
| `sd` | SD 卡 | `sd/README.md` |
| `touch` | 触摸检测 | `touch/README.md` |
| `flash` | GD5F SPI NAND Flash | `flash/README.md` |
| `gpio` | GPIO33-GPIO37 输出测试 | `gpio/README.md` |
| `gpio21` | GPIO21 上电拉高测试 | `gpio21/README.md` |
| `audio` | CI1306 离在线语音模块通信 | `audio/README.md` |
| `tools/esptool` | 烧录工具 | 内置 `esptool.exe` |

每个测试项目录中都包含：

- 主程序固件 `.bin`
- `bootloader/bootloader.bin`
- `partition_table/partition-table.bin`
- `flash_args`
- 对应测试说明 `README.md`

## 烧录脚本

双击运行：

```text
flash_esp32.bat
```

脚本会依次让你选择：

1. 需要烧录的测试固件：`4G`、`charge`、`lcd`、`sd`、`touch`、`flash`、`gpio`、`gpio21`、`audio`
2. 当前连接的串口，例如 `COM10`

烧录成功后，脚本会自动打开串口日志监视器。

监视器快捷键：

| 快捷键 | 功能 |
| --- | --- |
| `r` | 重启 ESP32 程序并继续查看日志 |
| `q` | 退出日志监视器 |

脚本会自动调用本目录内置的：

```text
tools/esptool/esptool.exe
```

不需要安装 ESP-IDF，也不需要手动输入烧录地址或另装串口日志工具。

## 命令行用法

也可以在 PowerShell 或 CMD 中指定参数运行。

查看当前可见串口：

```powershell
.\flash_esp32.ps1 -ListPorts
```

烧录指定固件：

```powershell
.\flash_esp32.ps1 -Firmware sd -Port COM10
```

可选固件名称：

```text
4G
charge
lcd
sd
touch
flash
gpio
gpio21
audio
```

烧录前先擦除 Flash：

```powershell
.\flash_esp32.ps1 -Firmware lcd -Port COM10 -EraseFlash
```

只烧录，不自动打开日志监视器：

```powershell
.\flash_esp32.ps1 -Firmware charge -Port COM10 -NoMonitor
```

修改日志监视器波特率：

```powershell
.\flash_esp32.ps1 -Firmware 4G -Port COM10 -MonitorBaud 115200
```

只打印烧录命令，不真正烧录：

```powershell
.\flash_esp32.ps1 -Firmware touch -Port COM10 -DryRun
```

## 串口选择说明

脚本默认只显示当前可见串口。

如果没有自动显示目标串口，但你确认设备串口号，可以在菜单里手动输入，例如：

```text
COM10
```

如需排查 Windows 保留过的串口名，可运行：

```powershell
.\flash_esp32.ps1 -ListPorts -IncludeReservedPorts
```

带 `reserved` 标记的串口通常只是历史保留名称，不一定有设备在线，正常烧录时不建议选择。

## 测试流程建议

1. 根据测试项目打开对应目录下的 `README.md`，先确认接线、外设准备和通过标准。
2. 使用 `flash_esp32.bat` 烧录对应固件。
3. 烧录完成后脚本会自动进入日志监视器。
4. 按对应 `README.md` 中的测试方法和通过标准执行测试。
5. 需要重新启动程序时，在日志监视器中按 `r`；测试结束时按 `q` 退出。

## 各测试项说明位置

4G 模块：

```text
4G/README.md
```

充电板/电池：

```text
charge/README.md
```

CO5300 屏幕：

```text
lcd/README.md
```

SD 卡：

```text
sd/README.md
```

触摸检测：

```text
touch/README.md
```

GD5F SPI NAND Flash：

```text
flash/README.md
```

GPIO33-GPIO37 输出测试：

```text
gpio/README.md
```

GPIO21 上电拉高测试：

```text
gpio21/README.md
```

CI1306 离在线语音模块通信：

```text
audio/README.md
```

## 常见问题

### 无法识别串口

- 确认 USB 线支持数据传输。
- 确认板子已上电。
- 确认 USB 转串口驱动已安装。
- 重新插拔设备后再次运行 `flash_esp32.bat`。
- 如果知道串口号，可在菜单中手动输入 `COMx`。

### 烧录连接失败

- 确认选择的是当前设备对应的串口。
- 确认板子进入下载模式，必要时把BOOT线接地使其复位。
- 确认串口没有被其他串口工具占用。
- 可尝试降低波特率：

```powershell
.\flash_esp32.ps1 -Firmware sd -Port COM10 -Baud 115200
```

### 烧录成功但测试无输出

- 确认烧录脚本选择的是同一个 COM 号。
- 确认日志监视器波特率正确，常用为 `115200`。
- 在日志监视器中按 `r` 重启程序并重新观察启动日志。
- 如果按 `r` 无法重启，可能该板子的 USB 转串口没有连接自动复位电路，请手动按复位键。

### 不确定应该烧录哪个固件

按硬件测试项目选择：

- 测 4G 模块：选择 `4G`
- 测充电、电池电压和充电状态：选择 `charge`
- 测 CO5300 屏幕：选择 `lcd`
- 测 SD 卡：选择 `sd`
- 测触摸检测输入：选择 `touch`
- 测 GD5F SPI NAND Flash：选择 `flash`
- 测 GPIO33-GPIO37 周期输出：选择 `gpio`
- 测 GPIO21 上电拉高：选择 `gpio21`
- 测 CI1306 离在线语音模块通信：选择 `audio`
