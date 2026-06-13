# ML307A-DSLN 4G 模块硬件测试说明

## 测试目标

验证 ESP32-S3 与 ML307A-DSLN 模块的基础硬件链路和联网状态，包括：

- UART 通信是否正常。
- SIM 卡是否识别。
- LTE 信号质量是否可用。
- 网络注册是否成功。
- 分组域附着和当前 IP 状态是否正常。

测试程序只做非破坏式查询，不主动修改 APN，不主动拨号，不发送业务数据。

## 硬件连接

| 原理图网络 | ESP32-S3 引脚 | 固件宏 | 说明 |
| --- | ---: | --- | --- |
| `4G_UART1_RX` | `GPIO41 / MTDI` | `ML307_TX_PIN` | ESP32 UART TX |
| `4G_UART1_TX` | `GPIO42 / MTMS` | `ML307_RX_PIN` | ESP32 UART RX |
| `DGND` | GND | - | 必须共地 |
| `VDD_4V` | 4G 供电 | - | ML307 模块供电 |

现场检查重点：

- 确认 ESP32 TX `GPIO41/MTDI` 与 `4G_UART1_RX` 连通。
- 确认 ESP32 RX `GPIO42/MTMS` 与 `4G_UART1_TX` 连通。
- ESP32-S3 与 ML307 必须共地。
- ML307 供电需要满足发射瞬态电流。
- SIM 卡可用且方向正确。
- LTE 天线连接牢靠。
- 如果硬件另有 `PWRKEY`、`EN`、`RESET` 等控制脚，测试前需保证模块已上电并处于唤醒状态。

## 测试方法

1. 确认 ML307 供电、GND、UART、SIM 卡和天线连接完成。
2. 启动 4G 测试固件并打开串口日志。
3. 固件会先等待 10 秒，然后固定使用 `115200` 循环发送 `AT` 探测。
4. 观察是否检测到 `AT -> OK`。
5. 检查模块信息是否能返回，包括版本、IMEI 和 ICCID。
6. 检查周期性 `STATE` 日志中的 `uart`、`sim`、`csq`、`registered`、`cgatt`、`mipcall_ip`。
7. 连续观察 3 到 5 分钟，确认状态稳定，无模块重启或反复掉线。

## 预期日志

检测到模块：

```text
ML307 responded to AT at 115200 baud
AT> AT
AT< AT | OK
```

状态汇总：

```text
STATE cycle=0 uptime_ms=... baud=115200 uart=PASS sim=PASS csq=18 dbm=-77 signal=fair cereg=1(home) cgreg=1(home) registered=PASS cgatt=PASS mipcall_ip=PASS required_result=PASS
```

## 通过标准

- `uart=PASS`：ESP32-S3 与 ML307 UART 通信正常。
- `sim=PASS`：SIM 卡可识别且 `CPIN READY`。
- `csq` 在 `1..31` 范围内，现场建议 `csq >= 10`。
- `registered=PASS`：`CEREG` 或 `CGREG` 为 `1` 或 `5`。
- 连续运行时无 UART 超时、模块重启、注册状态反复 FAIL/PASS。

辅助判断：

- `cgatt=PASS` 表示分组域已附着。
- `mipcall_ip=PASS` 表示当前已有 ML307 PDP/IP 状态。
- 这两项失败但 `registered=PASS` 时，通常不是 UART 硬件问题，需要结合 APN 和数据业务测试进一步确认。

## 异常排查

| 现象 | 优先检查 |
| --- | --- |
| 无 AT 响应 | ESP32 TX `GPIO41/MTDI`、ESP32 RX `GPIO42/MTMS` 网络连通性，GND 共地，ML307 供电，模块是否上电/唤醒 |
| 无 AT 响应但模块已上电 | 固件固定使用 `115200`，继续检查 UART 方向、AT 口选择、PWRKEY/RESET/EN 时序 |
| `sim=FAIL` | SIM 卡方向、卡座、欠费/停机、PIN 锁、SIM 相关焊接 |
| `csq=99` 或长期很低 | 天线、测试环境、供电、模块频段支持 |
| `cereg=2(searching)` | 正在搜网，可等待或更换测试位置 |
| `cereg=3(denied)` | SIM、运营商、频段、资费或白名单问题 |
| `registered=FAIL` 持续数分钟 | 天线、SIM、运营商网络、模块供电和复位状态 |
| `cgatt=FAIL` 或 `mipcall_ip=FAIL` | 若已注册，优先在数据业务测试中检查 APN/PDP 配置 |
