# JieLi 硬件测试固件使用说明

本目录用于交付杰理平台硬件测试固件。硬件测试工程师不需要安装开发环境，使用杰理专用烧录器和本目录内的脚本即可烧录。

## 目录说明

| 目录 | 用途 |
| --- | --- |
| `motor` | TMI8150B 双步进电机硬件测试固件和测试说明 |
| `photoelectricity` | 双路槽型光电检测板硬件测试固件和测试说明 |
| `flash_jieli.bat` | 双击使用的烧录入口 |
| `flash_jieli.ps1` | 实际执行烧录的 PowerShell 脚本 |
| `keys` | 默认 JieLi 烧录 key 文件目录 |

每个 demo 的测试逻辑和现场测试方法见对应目录下的 `README.md`：

- `motor/README.md`
- `photoelectricity/README.md`

## 烧录方法

1. 连接杰理专用烧录器和待测板，确认待测板供电正常。
2. 双击运行 `flash_jieli.bat`。
3. 根据菜单输入要烧录的 demo 序号或名称，例如 `motor` 或 `photoelectricity`。
4. 脚本提示后按回车开始烧录。
5. 烧录完成后根据对应 demo 的 `README.md` 执行硬件测试。

也可以在命令行中指定 demo：

```powershell
.\flash_jieli.ps1 -Demo motor
.\flash_jieli.ps1 -Demo photoelectricity
```

查看当前可烧录 demo：

```powershell
.\flash_jieli.ps1 -List
```

## 更换烧录 key

当前默认 key 文件为：

```text
keys\198GW_AC632X-0514.key
```

如果后续更换了烧录 key，推荐直接用新的 key 文件覆盖这个文件，并保持文件名不变。之后双击 `flash_jieli.bat` 或运行 `flash_jieli.ps1` 时，脚本会自动把该 key 复制到所选 demo 的下载目录并用于烧录。

也可以临时指定某个 key 文件：

```powershell
.\flash_jieli.ps1 -Demo motor -KeyFile D:\keys\new.key
.\flash_jieli.ps1 -Demo photoelectricity -KeyFile D:\keys\new.key
```

不建议直接修改 `motor\tools\download\standard` 或 `photoelectricity\tools\download\standard` 里的 key 文件，因为脚本每次运行前都会用 `keys` 目录或 `-KeyFile` 指定的 key 覆盖它。

## 不使用烧录 key

如果芯片没有被烧写过 key，烧录器可能提示 `KEY不匹配` 或 `芯片没有被烧写过KEY，请删除“-key<keyfile>参数”`。这类芯片需要用 `-NoKey` 参数烧录：

```powershell
.\flash_jieli.ps1 -Demo motor -NoKey
.\flash_jieli.ps1 -Demo photoelectricity -NoKey
```

也可以通过 bat 入口传入：

```bat
flash_jieli.bat -NoKey
```

如果希望双击 `flash_jieli.bat` 时默认不带 key，可以把 bat 文件里的：

```bat
set "DEFAULT_FLASH_ARGS="
```

改成：

```bat
set "DEFAULT_FLASH_ARGS=-NoKey"
```

`-NoKey` 不能和 `-KeyFile` 同时使用。默认不加 `-NoKey` 时，脚本仍会使用默认 key 文件。

## OTA 打包说明

`flash_jieli.bat` 默认只执行烧录，不再在烧录后生成 `update.ufw` / `nor_update.ufw`。杰理原始下载脚本会在烧录后对 `jl_isd.fw` 追加 `ota.bin` 和 `script.ver`，重复运行时可能出现 `fw文件中已经存在要添加的文件`，导致烧录脚本被误判为失败。

如果确实需要重新生成 OTA 升级包，可以先设置环境变量再运行脚本：

```powershell
$env:JIELI_GENERATE_OTA = "1"
.\flash_jieli.ps1 -Demo motor
```

普通现场烧录不需要设置这个环境变量。

## 注意事项

- 不要移动或删除各 demo 目录内的 `tools` 文件夹，杰理原始下载脚本依赖其中的相对路径。
- 烧录时请使用杰理专用烧录器；普通串口工具不能替代烧录器。
- 如果烧录失败，优先检查烧录器连接、目标板供电、下载夹具接触、烧录 key 和是否选择了正确 demo。
