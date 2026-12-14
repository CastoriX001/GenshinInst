# GenshinInst

GenshinInst 是一款用 **Godot 4.4.1** 开发的乐器演奏与跟练工具，灵感来自《原神》的乐器演奏玩法。由 [@西贝咕咕咕](https://space.bilibili.com/323632218) 开发，属于非官方玩家作品，与米哈游及 HoYoverse 无官方关联。

支持 10 件乐器和沃雅妮莎人声的演奏布局、键盘与触控、中英文切换、移调、效果器、文本谱编辑、自动演奏和跟练。可导入键位谱、Sky Music JSON 和 MIDI。MIDI 会按可用音域和音阶进行适配，部分音符可能被折回其他八度或近似到相邻音高。

**完整版已包含演奏所需的采样、字体和界面素材。** 用 Godot 4.4.1 打开 `project.godot`，等待首次导入完成，按 F5 即可试奏。

> 本项目所附的《原神》相关素材仅用于玩家二次创作和技术交流。项目的 GPLv3 许可适用于源代码，不涵盖第三方美术、录音、音乐、字体或商标。来源和署名不代表已获再分发许可。

[快速开始](#快速开始) · [试奏示例曲](#试奏-moonlit-current) · [素材来源与署名](#素材来源与署名) · [开源许可与版权声明](#开源许可与版权声明)

## AI 技术使用说明

GenshinInst 在开发者此前的 GenshinPiano 项目基础上开发。开发过程中主要使用了 `OpenAI GPT6.3-Astra` 和 `GPT6.2-Sol`，并使用 `DeepSeek-V4.1-Flash 1214` 辅助代码审计。

AI 参与了部分代码和测试脚本的编写、界面图形的制作、英文翻译，以及示例曲《Moonlit Current》的编排与验证。

**演奏、跟练和 MIDI 转谱均在本机完成。** 应用按音域、音阶和键位规则转换 MIDI。使用这些功能无需 AI 账号、API 密钥或联网推理，程序也不会将导入的乐谱、MIDI 或演奏数据发送给 AI 服务。点击关于页的外部链接会打开浏览器。

## 快速开始

1. 安装 [Godot 4.4.1 标准版](https://godotengine.org/download/archive/4.4.1-stable/)，无需 .NET。将源码包完整解压，保留隐藏文件。
2. 在 Godot 项目管理器里导入根目录的 `project.godot`。完整版包含 `zh-cn.ttf`、`art/` 和 `samples/`。
3. 等待资源导入完成，按 F5 运行主场景 `boot.tscn`。也可以在项目根目录执行以下命令，将 `godot` 换成本机的 Godot 可执行文件路径。

```sh
godot --headless --path . --import
godot --path .
```

进入演奏界面，试按 A、S、D、F。打开乐谱编辑器，粘贴下列练习，选择自动演奏或跟练。方括号中的键同时按下，短横线占一格休止。开启「空格停顿」时，空格也会影响节奏。

```text
(=96)(/2)
ASDF|[AG]-D-|
(+2)ASDF|(!)A---|
```

`(=96)` 设置 BPM，`(/2)` 表示每拍两格，`(+2)` 向上移调两个半音，`(!)` 重置标记。独占一行的长标记可写成 `@bpm 96`、`@grid 2`、`@transpose +2`、`@reset`。支持中文全角括号。

## 试奏 Moonlit Current

[示例目录](examples/) 内有一首为测试转谱编写的六轨、六段速度练习曲。三个文件只包含演奏数据，无录音或游戏采样。

1. 选择「跃律琴」，进入乐谱编辑器，关闭「空格停顿」，导入 [Moonlit-Current.mid](examples/Moonlit-Current.mid)，点击自动演奏。
2. 将编辑器内的键位与 [转换结果](examples/Moonlit-Current.txt) 对照。直接导入这份纯键位文本会丢失 MIDI 的原始起音时间。
3. 想用文本谱复现速度变化时，导入 [带时间标记的版本](examples/Moonlit-Current-timed.txt)。它将每拍分成 12 格，并在相应小节切换 BPM。换用其他乐器后，音域适配结果可能不同。

## 素材来源与署名

下表列出完整版实际使用的资源。感谢整理、制作和分享这些内容的作者。游戏原作及相关图像、文字、录音、音乐和表演等权利归各自权利人所有。

| 素材与路径 | 来源与制作说明 |
| --- | --- |
| 演奏音源 `samples/Starry/` | 10 件乐器及沃雅妮莎人声，共 185 个演奏采样。由星宇（StarryCosmosPiano）制作与维护的 [Genshin Impact Instrument SoundFont](https://github.com/StarryCosmosPiano/Genshin-Impact-Instrument-SoundFont) 转换而来。上游注明原始游戏音频来自《原神》（miHoYo / HoYoverse）。 |
| 界面音效 `samples/ui/` | `open.wav`、`close.wav`、`00001.wav`、`00002.wav` 为《原神》游戏中录制的素材。 |
| 默认背景 `art/5c125a1.png` | 取自[《原神》官方网站](https://ys.mihoyo.com/)。原图权利归相应权利人所有。 |
| 界面字体 `zh-cn.ttf` | 为《原神》游戏中的字体，字体内部名称为 `SDK_SC_Web Heavy`，文件内版权声明为 `(c) Copyright Beijing HANYI KEYIN Information Technology Co.`。字体的使用和分发受其自身许可约束。 |
| 乐器图标、天赋图标与介绍 | 《原神》游戏素材，取材于 [Enka Network](https://enka.network/) 与 [Yatta](https://gi.yatta.moe/) 整理的资料。详见[逐件来源对照表](ARTWORK.md#图标与资料来源)。 |
| 按键、装饰和应用图标 | 部分 SVG 由开发者参考《原神》界面手绘、描摹或重绘。应用图标基于风物之诗琴图标制作。[美术素材说明](ARTWORK.md) |
| 内置示例谱 `local_content.json` | 风物之诗琴键位谱，曲目为《原神》Main Theme。随附的是演奏指令，原曲及相关权利归各自权利人所有。 |
| 《Moonlit Current》 `examples/` | 为本项目测试 MIDI 转谱与变速演奏编写的练习曲，含 MIDI 和两个文本版本。 |

## 开源许可与版权声明

本项目源代码采用 [GNU General Public License v3.0（GPLv3）](LICENSE)。

《原神》及相关角色、图像、文字、音频和表演等内容的权利归各自权利人所有。项目的 GPLv3 许可不涵盖这些第三方素材。详见[图形素材说明](ARTWORK.md)。

## 致谢与反馈

感谢星宇（StarryCosmosPiano）整理和维护乐器音源，感谢 Enka Network 和 Yatta 整理游戏资料，也感谢每一位参与试用、提供建议的玩家。

欢迎通过项目 Issues 或 [Bilibili 私信](https://space.bilibili.com/323632218) 联系我。如有内容涉及版权或其他权利问题，请告知相关文件和具体情况，我会尽快核实并妥善处理。
