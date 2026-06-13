# 双路光电检测板硬件测试说明

## 测试目的

验证两路槽型光电检测信号是否能被杰理主控正常驱动和读取，重点确认遮挡和无遮挡时输入电平能稳定翻转。

## 硬件连接

| 通道 | 发射端控制 | 接收端输入 | 杰理 IO |
| --- | --- | --- | --- |
| 头部光电 | `HEAD_LIGHTin` | `HEAD_LIGHTout` | `PC2` 输出，`PC3` 输入 |
| 底部光电 | `LOW_LIGHTin` | `LOW_LIGHTout` | `PB1` 输出，`PB0` 输入 |
| 调试串口 TX | - | - | `PB5` |

调试串口连接方式：`PB5` 接 USB-TTL 的 RX，GND 共地，串口参数 `1000000 baud, 8N1`。

## 上电后的测试逻辑

1. 将 `HEAD_LIGHTin` 和 `LOW_LIGHTin` 配置为输出并拉高，打开光电发射端。
2. 将 `HEAD_LIGHTout` 和 `LOW_LIGHTout` 配置为输入。
3. 启动后打印两路初始状态。
4. 每 500 ms 读取两路光电输入。
5. 任一路状态变化时打印 `CHANGE` 日志，并累加 `changes` 计数。
6. 每 2 s 打印一次当前 `STATE`。

通常情况下：

| 光电槽状态 | 日志中的 `raw` |
| --- | --- |
| 无遮挡 | `raw=0` |
| 被遮挡 | `raw=1` |

如果实际板子的输出逻辑相反，也可以接受；硬件测试的核心判定是无遮挡和遮挡时 `raw` 必须稳定翻转。

## 现场测试方法

1. 在 `hardware_test_app\JieLi` 目录运行 `flash_jieli.bat`，选择 `photoelectricity` 烧录。
2. 烧录完成后给待测板和光电检测板上电。
3. 使用串口工具连接 `PB5`，参数设置为 `1000000 baud, 8N1`。
4. 确认启动日志出现：

```text
[PHOTO_TEST] init: HEAD in=PC2 out=PC3, LOW in=PB1 out=PB0
[PHOTO_TEST] keep the slot clear: raw should be 0; block it: raw should be 1
[PHOTO_TEST] HEAD BOOT raw=...
[PHOTO_TEST] LOW BOOT raw=...
```

5. 测试头部光电：保持无遮挡，记录 `HEAD raw`；用不透明物体遮挡光电槽，确认出现 `HEAD CHANGE`。
6. 测试底部光电：保持无遮挡，记录 `LOW raw`；用不透明物体遮挡光电槽，确认出现 `LOW CHANGE`。
7. 每路建议连续遮挡和放开 10 次，确认 `raw` 每次都稳定翻转，`changes` 持续递增。

典型变化日志：

```text
[PHOTO_TEST] HEAD CHANGE raw=1 blocked=1 changes=3
[PHOTO_TEST] LOW STATE raw=0 blocked=0 changes=2
```

## 通过标准

- 两路光电在无遮挡和遮挡时 `raw` 都能稳定翻转。
- 每次状态变化都会输出对应通道的 `CHANGE` 日志。
- 连续 10 次遮挡和放开测试无漏检、无明显抖动。

## 常见异常检查

| 现象 | 检查项 |
| --- | --- |
| 某一路 `raw` 一直不变 | 检查该路发射端、接收端、连接器和线束 |
| `raw` 一直为 `1` | 检查光电槽是否长期被遮挡、发射端是否没有打开、供电是否正常 |
| `raw` 一直为 `0` | 检查接收端是否短接到地、光电接收管是否异常导通 |
| 遮挡时日志抖动 | 检查机械安装间隙、光电槽位置和线束接触 |
| 串口无日志 | 检查是否接到 `PB5`，波特率是否为 `1000000`，并确认共地 |
