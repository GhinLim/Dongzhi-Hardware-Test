# 充电板/电池硬件测试说明

## 测试目标

验证电池采样、充电状态脚和电源保持信号是否正常，包括：

- 电池电压 ADC 采样是否准确。
- 充电中状态 `CHRG` 是否正确。
- 充满/待机状态 `STDBY` 是否正确。
- `PWR_ON_OFF` 拉高后系统是否能持续运行。
- 充电过程中的电池电压变化是否合理。

## 硬件连接

| 信号 | ESP32-S3 GPIO | 说明 |
| --- | ---: | --- |
| BAT_ADC | GPIO8 / ADC1_CH7 | 电池电压分压采样 |
| CHRG | GPIO17 | 充电中状态，低有效 |
| STDBY | GPIO18 | 充满/待机状态，低有效 |
| PWR_ON_OFF | GPIO21 | 主板升压电源使能保持，启动后拉高 |

电池采样分压：

```text
VBAT -> 200K -> BAT_ADC -> 100K -> GND
```

因此日志中的 `battery_mv` 按 `BAT_ADC` 电压约 3 倍换算。

## 测试方法

1. 接入单节锂电池并启动测试固件。
2. 用万用表测量电池座 `VBAT` 对 `GND`。
3. 对比串口日志中的 `battery_mv`，建议误差不超过 `±100mV`。
4. 插入 USB-C 充电线。
5. 电池未满时，确认进入 `CHARGING`。
6. 电池满电或接近满电时，确认进入 `STANDBY_DONE`。
7. 连续观察 3 到 5 分钟，确认 `battery_mv` 在充电时缓慢上升，状态脚无异常抖动。

如果串口监视器使用的就是充电 USB-C 口，测试“拔掉 USB”状态时需要改用外部 UART 或 JTAG 保持日志输出。

## 状态说明

充电状态：

| CHRG | STDBY | 日志 `charge` | 含义 |
| ---: | ---: | --- | --- |
| 0 | 1 | CHARGING | 正在充电 |
| 1 | 0 | STANDBY_DONE | 充满或待机 |
| 1 | 1 | IDLE_OR_FAULT | 未接 USB、无电池、温度异常或空闲 |
| 0 | 0 | INVALID_BOTH_LOW | 异常状态 |

电池状态：

| 日志 `battery` | 含义 |
| --- | --- |
| NO_BAT_OR_ADC_OPEN | 无电池、采样开路或电池严重欠压 |
| LOW | 电池电压偏低 |
| NORMAL | 电池电压正常 |
| FULL | 电池接近满电 |
| OVERVOLTAGE | 电池电压过高，应立即复核 |

## 预期日志

启动或周期日志：

```text
STATE uptime_ms=... charge=CHARGING chrg_gpio=0 standby_gpio=1 charge_changes=0 battery=NORMAL battery_mv=3864 level=62% adc_mv=1288 adc_raw=...
```

充电状态变化：

```text
CHARGE_CHANGE uptime_ms=... charge=STANDBY_DONE chrg_gpio=1 standby_gpio=0 charge_changes=1 battery=FULL battery_mv=4203 level=100% adc_mv=1401 adc_raw=...
```

## 通过标准

- `PWR_ON_OFF` 拉高后系统持续运行，不反复掉电重启。
- `battery_mv` 与万用表测量值基本一致。
- 低电量电池接 USB 后能进入 `CHARGING`。
- 满电或接近满电后能进入 `STANDBY_DONE`。
- `CHRG` 和 `STDBY` 不会长期同时为 0。
- 充电状态变化时日志能打印 `CHARGE_CHANGE`。

## 异常排查

| 现象 | 优先检查 |
| --- | --- |
| `battery_mv` 明显偏低或为 0 | 电池座、GND、BAT_ADC 分压电阻、GPIO8 焊接 |
| 已接电池但 `NO_BAT_OR_ADC_OPEN` | 电池连接、分压电阻、BAT_ADC 到 ESP32 走线 |
| 插 USB 后未满电但不显示 `CHARGING` | USB-C 5V、充电芯片、CHRG 状态线、GPIO17 |
| 满电后仍长时间 `CHARGING` | 电池实际电压、STDBY 状态线、充电芯片 |
| 持续 `IDLE_OR_FAULT` | USB 输入、电池连接、NTC/温度保护、CHRG/STDBY 排线 |
| 持续 `INVALID_BOTH_LOW` | GPIO17/GPIO18 短路、排线压偏、状态脚焊接 |
| `OVERVOLTAGE` | 立即用万用表复核电池电压和充电电路 |
