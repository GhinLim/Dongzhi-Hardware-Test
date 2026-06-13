# ESP32-S3R8 GPIO33-GPIO37 周期输出测试 Demo

用于测试 ESP32-S3R8 的 `GPIO33` 到 `GPIO37` 是否可以正常作为数字输出工作。

## 测试逻辑

程序启动后会：

1. 将 `GPIO33`、`GPIO34`、`GPIO35`、`GPIO36`、`GPIO37` 配置为普通推挽输出。
2. 先把 5 个 GPIO 全部输出低电平。
3. 每 `500ms` 输出下一个 5-bit 计数模式，循环范围为 `0x00` 到 `0x1F`。
4. 串口日志会打印当前 `pattern` 和每个 GPIO 的逻辑电平。

位映射如下：

| GPIO | 对应 bit | 翻转周期 |
| ---: | ---: | --- |
| GPIO33 | bit0 | 约 1 秒 |
| GPIO34 | bit1 | 约 2 秒 |
| GPIO35 | bit2 | 约 4 秒 |
| GPIO36 | bit3 | 约 8 秒 |
| GPIO37 | bit4 | 约 16 秒 |

这种 5-bit 计数模式适合用示波器、逻辑分析仪或万用表观察。每根引脚都有周期性变化，而且频率不同，方便区分是否接错线或短路。

## 编译和烧录

进入 demo 目录：

```bash
cd hardware_test_demo/esp32s3r8_gpio33_37_test
```

设置目标芯片：

```bash
idf.py set-target esp32s3
```

编译、烧录并打开串口监视器：

```bash
idf.py -p PORT build flash monitor
```

将 `PORT` 替换为实际串口，例如 Windows 下的 `COM10`。

## 预期日志

```text
I (...) gpio33_37_test: ESP32-S3R8 GPIO33-GPIO37 output toggle test
I (...) gpio33_37_test: Pattern steps every 500 ms: GPIO33=bit0, GPIO34=bit1, GPIO35=bit2, GPIO36=bit3, GPIO37=bit4
I (...) gpio33_37_test: step=0 pattern=0x00 GPIO33=0 GPIO34=0 GPIO35=0 GPIO36=0 GPIO37=0
I (...) gpio33_37_test: step=1 pattern=0x01 GPIO33=1 GPIO34=0 GPIO35=0 GPIO36=0 GPIO37=0
I (...) gpio33_37_test: step=2 pattern=0x02 GPIO33=0 GPIO34=1 GPIO35=0 GPIO36=0 GPIO37=0
```

## 测试判定

通过：

- `GPIO33` 到 `GPIO37` 都能观察到周期性高低电平变化。
- 每根线的变化频率与上表基本一致。
- 串口日志中的电平变化和外部测量结果一致。

不通过：

- 某个 GPIO 始终为高、始终为低或波形异常。
- 相邻 GPIO 波形完全相同，且不符合 5-bit 计数模式，需重点检查短路或焊接问题。
- 输出电平幅值明显异常，需检查供电域、外部负载或被测点连接。

## 注意事项

- 本 demo 会主动驱动 `GPIO33` 到 `GPIO37`，烧录前请确认这些引脚没有连接到不能被直接驱动的外设或电源网络。
- GPIO 只能驱动小电流测试负载。不要直接带继电器、马达、灯带等大电流负载。
- 本 demo 默认不启用 PSRAM，目的是避免 Octal SPI flash/PSRAM 复用配置占用 `GPIO33` 到 `GPIO37`，影响引脚输出测试。
- 如果当前硬件已经把 `GPIO33` 到 `GPIO37` 作为 MSPI/Octal SPI flash 或 PSRAM 总线使用，不要运行本 demo 去驱动这些引脚。
- 如果你的正式固件需要启用 PSRAM，请先确认硬件设计中 `GPIO33` 到 `GPIO37` 没有被 MSPI/Octal SPI 总线占用，再把该测试逻辑移植过去。
