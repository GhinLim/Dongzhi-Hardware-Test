# CO5300 屏幕硬件测试说明

## 测试目标

验证 390 x 450 CO5300 QSPI 屏幕硬件是否正常，包括：

- 屏幕供电、复位脚、CS 脚和 QSPI 数据线。
- CO5300 初始化、显示窗口和 RGB565 颜色顺序。
- 红、绿、蓝、白、黑等基础色显示。
- 灰阶、棋盘格、边框和角标显示。
- 亮度调节是否有效。
- 动态刷新是否稳定。

## 硬件连接

目标芯片：ESP32-S3

| CO5300 信号 | ESP32-S3 GPIO |
| --- | ---: |
| RST | GPIO46 |
| CS | GPIO38 |
| CLK | GPIO10 |
| SIO0 | GPIO13 |
| SIO1 | GPIO12 |
| SIO2 | GPIO11 |
| SIO3 | GPIO14 |

屏幕参数：

| 项目 | 值 |
| --- | --- |
| 驱动 IC | CO5300 |
| 接口 | QSPI |
| 分辨率 | 390 x 450 |
| 像素格式 | RGB565 |
| RGB 顺序 | RGB |
| 颜色反相 | 关闭 |
| X/Y 镜像 | 关闭 |

## 测试方法

1. 启动 LCD 测试固件。
2. 观察屏幕直接刷屏阶段是否按顺序显示以下画面：
   - 全屏白、黑、红、绿、蓝。
   - 竖向色条：红、绿、蓝、黄、青、品红、白、黑。
   - 从左到右的灰阶渐变。
   - 黑白棋盘格。
   - 白色边框、四角彩色角标和中心十字线。
   - 20%、50%、100% 亮度阶梯。
3. 直接刷屏结束后，继续观察动态界面中的色块、灰阶块、进度条和圆弧。
4. 同时查看串口日志，确认测试阶段按顺序执行。

串口日志应包含类似信息：

```text
Direct LCD hardware test stage: draw without LVGL first
Direct LCD test: full-screen white
Direct LCD test: full-screen black
Direct LCD test: full-screen red
Direct LCD test: full-screen green
Direct LCD test: full-screen blue
Direct LCD test: vertical RGB/CMY/white/black color bars
Direct LCD test: left-to-right grayscale ramp
Direct LCD test: black/white checkerboard
Direct LCD test: border, corner markers and center cross
Direct LCD test: brightness 20%
Direct LCD test: brightness 50%
Direct LCD test: brightness 100%
Direct LCD hardware test stage done, continue with LVGL
```

## 通过标准

- 白屏亮度均匀，无明显暗块、闪烁、竖线或横线。
- 黑屏无大面积异常亮点；少量坏点按屏厂标准判定。
- 红、绿、蓝颜色纯正，色条顺序正确。
- 灰阶渐变连续，无明显断阶、偏色或固定位置噪点。
- 棋盘格边界清晰，无大面积拖影、花屏或周期性错位。
- 边框完整贴近屏幕四边。
- 四角标记位置正确：左上红、右上绿、左下蓝、右下黄。
- 亮度阶梯能明显从低亮变到中亮再到高亮。
- 动态界面持续刷新，进度条和圆弧不卡死。

## 异常排查

| 现象 | 优先检查 |
| --- | --- |
| 完全黑屏 | 屏幕供电、RST、CS、排线、背光/显示使能 |
| 白屏但无图案 | CLK/SIO0-SIO3 线序、QSPI 焊接、CS、屏幕初始化 |
| 颜色明显错误 | RGB/BGR 顺序、RGB565 字节序、屏幕供应商初始化参数 |
| 图案偏移或边框缺边 | 分辨率、显示窗口、mirror 配置、屏幕型号是否一致 |
| 花屏或随机噪点 | QSPI 线序、焊接、屏线接触、时钟频率、供电纹波 |
| 亮度不变化 | CO5300 亮度控制、屏幕模组是否支持寄存器亮度调节 |
| 直接刷屏正常但动态界面异常 | 刷新链路、DMA 缓冲、任务栈、系统稳定性 |
