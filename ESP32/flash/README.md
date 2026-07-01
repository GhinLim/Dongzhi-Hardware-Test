# GD5F1GQ4UB SPI NAND Flash 硬件测试与下载 Demo

用于验证 `AI-CAR-MAIN-V3.0.0` 主板上的外接大容量 SPI NAND Flash，并可选支持通过 Wi-Fi/HTTP 下载 `assets.bin` 到该 Flash。

## 测试对象

- 器件：GigaDevice `GD5F1GQ4UB`
- 容量：1 Gbit SPI NAND
- 主控：ESP32-S3
- 测试固件：`gd5f_spi_nand_test`
- 默认模式：执行 Read ID、寄存器读取、block0/page0 读取和单 block 擦写校验
- 可选模式：从 HTTP 下载 `assets.bin`，写入外接 GD5F，并读回做 SHA256 校验

## 引脚关系

测试 Flash 时不要插 TF 卡。

| GD5F1GQ4UB 引脚 | 原理图网络 | ESP32-S3 GPIO | 含义 |
| --- | --- | --- | --- |
| `SI / SIO0` | `SD_MOSI` | `GPIO1` | ESP32 输出到 Flash |
| `SCLK` | `SD_SCK` | `GPIO2` | SPI 时钟 |
| `SO / SIO1` | `SD_MISO` | `GPIO3` | Flash 输出到 ESP32 |
| `CS#` | `SD_CS` | `GPIO47` | Flash 片选 |
| `VCC` | `D3V3` | 3.3V | Flash 供电 |
| `VSS` | `DGND` | GND | 地 |
| `WP# / SIO2` | `DGND` | 未接 GPIO | 本 Demo 不测 Quad SPI |
| `HOLD# / SIO3` | `D3V3` | 拉高 | 禁用 HOLD |

## 默认硬件测试流程

固件默认不启用网络下载，启动后自动执行：

1. 初始化 SPI3，频率默认 10 MHz。
2. 发送 `FFh` Reset。
3. 发送 `9Fh` Read ID，期望 `C8 D1`。
4. 读取 `A0/B0/C0/D0/F0` 特性和状态寄存器。
5. 读取 `block 0 / page 0`，打印主区前 64 字节和 spare 区前 16 字节。
6. 从 `block 1023` 向低地址扫描，选择第一个坏块标记为 `0xFF` 的 block。
7. 解锁 block protection，擦除选中 block，写入 2048 字节测试 pattern，读回逐字节校验。
8. 若 `CONFIG_GD5F_CLEAN_AFTER_TEST=y`，测试结束后再次擦除该测试 block。

通过日志示例：

```text
read id @00h: manufacturer=0xC8 device=0xD1
erase verify passed
program verify passed
cleanup verify passed
GD5F SPI NAND hardware test finished
```

如果 Read ID 不是 `C8 D1`，固件会停止页读取和擦写流程，并进入 Read ID 探测循环：每 `500 ms` 发送一次 `9Fh` Read ID，便于用示波器或逻辑分析仪触发 `GPIO47 / CS#` 下降沿观察 `CS/SCLK/MOSI/MISO`。

## 可选：HTTP 下载 assets.bin 到 GD5F

该功能默认关闭。启用后，固件会：

1. 完成默认的非破坏性检测。
2. 连接配置的 Wi-Fi。
3. 从 `CONFIG_GD5F_ASSETS_URL` 通过 HTTP 下载 `assets.bin`。
4. 从高地址 block 向低地址扫描可用 block，跳过坏块标记不是 `0xFF` 的 block。
5. 每个数据 block 写入前先擦除，再按 2048 字节页写入。
6. 下载完成后从 GD5F 全量读回，重新计算 SHA256，与下载过程计算的 SHA256 比对。
7. 校验通过后，把文件大小、SHA256 和物理 block 映射写入元数据 block。

默认布局：

- 元数据区：在 `block 1..7` 中选择第一个坏块标记为 `0xFF` 的 block。
- 数据区：从 `block 1023` 向下扫描到 `block 8`。
- `assets.bin` 当前大小约 129,295,042 字节，需要约 987 个 block；GD5F 容量接近上限，坏块过多时会报容量不足。

启用下载模式时需要在 `sdkconfig` 或 menuconfig 中设置：

```text
CONFIG_GD5F_ENABLE_ASSETS_DOWNLOAD=y
CONFIG_GD5F_WIFI_SSID="你的WiFi名称"
CONFIG_GD5F_WIFI_PASSWORD="你的WiFi密码"
CONFIG_GD5F_ASSETS_URL="http://电脑IP:8000/assets.bin"
```

PC 侧可以在 `assets.bin` 所在目录启动临时 HTTP 服务：

```powershell
cd hardware_test_demo\gd5f_spi_nand_test
python -m http.server 8000
```

下载模式通过日志示例：

```text
Wi-Fi connected, IP=...
HTTP status=200 content_length=129295042
download/write progress: ...
download SHA256=...
readback SHA256=...
readback SHA256 verify passed
metadata written
GD5F SPI NAND hardware test finished
```

## 失败定位

| 现象 | 可能原因 | 检查建议 |
| --- | --- | --- |
| Read ID 为 `FF FF` | MISO 上拉、Flash 未响应、CS 未拉低 | 检查 CS、SCLK、MISO、Flash 供电，确认 TF 卡未插入 |
| Read ID 为 `00 00` | MISO 被拉低、短路、Flash 供电异常或 HOLD# 异常 | 检查 MISO 对地、D3V3、HOLD# 是否为高电平 |
| Read ID 不是 `C8 D1` | 器件型号不符或总线干扰 | 使用 500 ms Read ID 探测循环观察 GPIO47/CS# 和 SPI 波形 |
| 扫描时跳过某个 block | 该 block 坏块标记不是 `0xFF` | 属于正常保护行为，固件会继续寻找可用 block |
| 下载时报容量不足 | `assets.bin` 接近 NAND 总容量，坏块数量较多 | 更换 Flash 或减小资源文件 |
| HTTP 打不开 | URL/IP/防火墙/Wi-Fi 配置错误 | PC 和板子需在同一网络，先用浏览器访问该 URL 验证 |
| SHA256 不一致 | 写入、读回、总线信号或供电存在问题 | 降低 SPI 频率，检查焊接、供电和 SPI 波形 |
