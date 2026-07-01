# ESP32-S3 GPIO21 上电拉高测试 Demo

这是一个独立 ESP-IDF demo，用于验证 ESP32-S3 启动后能否把 `GPIO21` 配置为普通数字输出并保持高电平，同时开启输入通道用于日志回读。

## 测试逻辑

程序启动后会：

1. 将 `GPIO21` 配置为输入输出模式。
2. 关闭内部上拉、下拉和中断。
3. 立即调用 `gpio_set_level(GPIO_NUM_21, 1)` 输出高电平。
4. 每 `2s` 打印一次当前读取到的 `GPIO21` 电平。

## 编译和烧录

进入 demo 目录：

```bash
cd hardware_test_demo/esp32s3_gpio21_high_test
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
I (...) gpio21_high_test: ESP32-S3 GPIO21 output high test started
I (...) gpio21_high_test: GPIO21 is configured as input/output and set to HIGH
I (...) gpio21_high_test: GPIO21 level=1
```

## 测试判定

通过：

- 程序启动后，万用表或示波器测得 `GPIO21` 为高电平。
- 串口日志持续打印 `GPIO21 level=1`。

不通过：

- `GPIO21` 一直为低电平、悬空或电压明显异常。
- 串口日志没有启动信息，或持续打印 `GPIO21 level=0`。

## 注意事项

- 烧录前确认 `GPIO21` 没有连接到会被高电平误触发或不能被直接驱动的外设。
- GPIO 只能驱动小电流测试负载，不要直接连接继电器、马达、灯带等大电流负载。
- 如果板级设计已经把 `GPIO21` 复用给其他外设，请先确认该外设允许在启动后被拉高。
