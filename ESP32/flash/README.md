# GD5F1GQ4UB SPI NAND Flash 硬件测试说明

用于验证 `AI-CAR-MAIN-V3.0.0` 主板上的外置大容量 SPI NAND Flash 硬件链路。

## 测试对象

- 器件：GigaDevice `GD5F1GQ4UB`
- 容量：1 Gbit SPI NAND
- 主控：ESP32-S3
- 测试固件：`gd5f_spi_nand_test`
- 固件默认从 `block 1023` 向低地址扫描，选择第一个坏块标记为 `0xFF` 的 block 执行擦写测试，测试通过后会再次擦除该 block

## 接线关系

测试 Flash 时不要插 TF 卡。

| GD5F1GQ4UB 引脚 | 原理图网络 | ESP32-S3 GPIO | 测试含义 |
| --- | --- | --- | --- |
| `SI / SIO0` | `SD_MOSI` | `GPIO1` | ESP32 输出到 Flash |
| `SCLK` | `SD_SCK` | `GPIO2` | SPI 时钟 |
| `SO / SIO1` | `SD_MISO` | `GPIO3` | Flash 输出到 ESP32 |
| `CS#` | `SD_CS` | `GPIO47` | Flash 片选 |
| `VCC` | `D3V3` | 3.3V | Flash 供电 |
| `VSS` | `DGND` | GND | 地 |
| `WP# / SIO2` | `DGND` | 未接 GPIO | 本板不测 Quad SPI |
| `HOLD# / SIO3` | `D3V3` | 拉高 | 禁用 HOLD |

## 测试前检查

1. 确认被测板为 `AI-CAR-MAIN-V3.0.0` 或同等 Flash 接线版本。
2. 确认 TF 卡座未插卡。
3. 确认 D3V3 供电正常，Flash VCC 对 GND 约 3.3V。
4. 如果同一块 NAND 内已有业务数据，先确认允许擦写高地址空闲 block。

## 自动测试流程

固件启动后会自动执行以下流程：

1. 初始化 SPI3，频率 10 MHz。
2. 发送 `FFh` Reset。
3. 发送 `9Fh` Read ID。
4. 读取 `A0/B0/C0/D0/F0` 特性和状态寄存器。
5. 读取 `block 0 / page 0`，打印主区前 64 字节和 spare 区前 16 字节。
6. 从 `block 1023` 向低地址扫描 spare 区坏块标记，选择第一个标记为 `0xFF` 的 block。
7. 写 `A0h=0x00` 解除 block lock。
8. 擦除选中的测试 block。
9. 校验擦除后主区全 `0xFF`。
10. 写入 2048 字节测试 pattern。
11. 读回并逐字节比对。
12. 再次擦除选中的测试 block 并校验清理结果。

如果 Read ID 不是 `C8 D1`，固件会停止页读取和擦写流程，并进入 Read ID 探测循环：每 `500 ms` 发送一次 `9Fh` Read ID，方便使用示波器或逻辑分析仪触发 `GPIO47 / CS#` 下降沿观察 `CS/SCLK/MOSI/MISO`。

## 通过标准

串口日志中应看到以下关键信息：

```text
read id @00h: manufacturer=0xC8 device=0xD1
erase verify passed
program verify passed
cleanup verify passed
GD5F SPI NAND hardware test finished
```

满足以上日志，判定 Flash 焊接、供电、CS、SCLK、MOSI、MISO 基础链路通过。

## 失败判定和定位

| 现象 | 可能原因 | 检查建议 |
| --- | --- | --- |
| Read ID 为 `FF FF` | MISO 上拉、Flash 未响应、CS 未拉低 | 查 CS、SCLK、MISO、Flash 供电，确认 TF 卡未插入 |
| Read ID 为 `00 00` | MISO 被拉低、短路、Flash 未供电异常，或 HOLD# 异常 | 查 MISO 对地、焊接短路、D3V3、HOLD# 是否为高电平 |
| Read ID 不是 `C8 D1` | 器件型号不符或总线干扰 | 固件会进入 500 ms Read ID 探测循环；用示波器或逻辑分析仪触发 GPIO47/CS# 下降沿，核对 BOM、丝印、TF 卡座状态 |
| 进入探测循环后测不到 CS# 脉冲 | 未运行新版固件、测点不是 SD_CS/GPIO47、CS 线路断开或 GPIO47 未到达 Flash | 先看串口是否打印 `trigger on CS/GPIO47 falling edge`，再分别量 ESP32-S3 GPIO47 引脚和 Flash CS# 引脚 |
| 扫描时跳过某个 block | 该 block 坏块标记不是 `0xFF` | 属于正常保护行为；固件会继续向低地址寻找可测试 block |
| 擦除失败 `E_FAIL` | block 被保护、坏块、写使能异常 | 查看 `A0` 寄存器、确认选中的测试 block 坏块标记 |
| 写入失败 `P_FAIL` | block 坏块或写入前未擦除干净 | 换测试 block 或复测擦除流程 |
| program verify failed | MOSI/MISO/SCLK 信号质量问题 | 降低频率、检查焊接和走线、用示波器看 SPI |
| Page Read ECC 警告 | 读页存在 ECC 状态 | 若只发生在非测试页，记录；若测试 block 复现，判定异常 |

