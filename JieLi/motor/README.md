# TMI8150B 双步进电机硬件测试说明

## 测试目的

验证 TMI8150B 步进电机驱动板和两路电机连接是否正常，包括 SPI 通信、驱动使能和两路电机正反转动作。

## 硬件连接

| 信号 | 杰理 IO |
| --- | --- |
| TMI8150B `EN` | `PB3` |
| TMI8150B `CS` | `PB11` |
| TMI8150B `SDI` | `PB10` |
| TMI8150B `SCLK` | `PB9` |
| TMI8150B `SDO` | `PB8` |
| 调试串口 TX | `PB5` |

两个步进电机分别接到 TMI8150B 的两路输出：

| 电机 | TMI8150B 输出 | 测试日志 |
| --- | --- | --- |
| 电机 A / MOTOR1 | `OUT1/OUT2` | `axis A` |
| 电机 B / MOTOR2 | `OUT3/OUT4` | `axis B` |

测试固件会先测试电机 A，再测试电机 B。当前逻辑是顺序测试，不是两个电机同时转动。

调试串口只需要接 `PB5` 到 USB-TTL 的 RX，并共地，串口参数 `1000000 baud, 8N1`。`PB9` 是 TMI8150B 的 `SCLK`，不要接作串口。

## 上电后的测试逻辑

固件启动后会自动执行一次测试：

1. 初始化 TMI8150B 控制引脚。
2. 读取 TMI8150B `CHIP_ID`，期望值为 `0x5e`。
3. 电机 A 正转 256 个脉冲。
4. 电机 A 反转 256 个脉冲。
5. 电机 B 正转 256 个脉冲。
6. 电机 B 反转 256 个脉冲。
7. 停止两个电机并关闭驱动使能。

## 现场测试方法

1. 在 `hardware_test_app\JieLi` 目录运行 `flash_jieli.bat`，选择 `motor` 烧录。
2. 烧录完成后给待测板和电机驱动板上电。
3. 观察电机 A 是否先正转再反转。
4. 观察电机 B 是否先正转再反转。
5. 如需看日志，使用串口工具连接 `PB5`，参数设置为 `1000000 baud, 8N1`。

典型日志如下：

```text
[TMI8150B] motor hardware test start
[TMI8150B] chip_id=0x5e expected=0x5e
[TMI8150B] axis A forward
[TMI8150B] axis A reverse
[TMI8150B] axis B forward
[TMI8150B] axis B reverse
[TMI8150B] motor hardware test end
```

## 通过标准

- 日志中 `chip_id` 为 `0x5e`。
- 电机 A 能正转和反转，动作方向稳定。
- 电机 B 能正转和反转，动作方向稳定。
- 测试结束后两个电机停止，无持续抖动或异常发热。

## 常见异常检查

| 现象 | 检查项 |
| --- | --- |
| `chip_id` 不正确或无日志 | 检查 TMI8150B 供电、`CS/SDI/SCLK/SDO` 连接和共地 |
| 两个电机都不动 | 检查 `EN/PB3`、驱动板供电和电机接口 |
| 只有一路电机不动 | 检查对应电机线序、接口和驱动输出 |
| 电机方向不符合预期 | 检查电机线序 |
| 串口无日志 | 检查是否接到 `PB5`，并确认 USB-TTL 与主板共地 |
