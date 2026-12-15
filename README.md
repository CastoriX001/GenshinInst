<h1 align="center">
  <img src="./art/app_icons/icon_512.png" width="128" height="128" alt="GenshinInst 星弧音符标志">
  <br>
  GenshinInst
</h1>

<p align="center">
  <strong>用键盘或触屏，奏响《原神》里的旋律</strong><br>
  10 件乐器与沃雅妮莎人声 · 乐谱编辑 · MIDI 导入 · 自动演奏与跟练
</p>

<p align="center">
  <a href="#快速开始">快速开始</a> ·
  <a href="#试奏-moonlit-current">试奏示例曲</a> ·
  <a href="#素材来源与署名">素材署名</a> ·
  <a href="#开源许可与版权声明">开源许可</a> ·
  <a href="#致谢与反馈">反馈</a>
</p>

<p align="center">
  <a href="https://github.com/CastoriX001/GenshinInst">GitHub</a> ·
  <a href="https://gitee.com/SibeiLinmu/genshin-inst">Gitee</a> ·
  <a href="https://space.bilibili.com/323632218">Bilibili @西贝咕咕咕</a>
</p>

## 演奏与跟练

GenshinInst 是由 [@西贝咕咕咕](https://space.bilibili.com/323632218) 使用 **Godot 4.4.1** 开发的非官方玩家作品，灵感来自《原神》的乐器演奏玩法，与米哈游及 HoYoverse 无官方关联。

- **自由演奏**　用键盘或触屏弹奏，随时切换音源、移调或调整效果器。界面支持中文和英文。
- **乐谱编辑**　输入键位谱或数字谱，也可以导入 Sky Music JSON 和 MIDI。转换 MIDI 时，超出音域的音符可能折回其他八度或取相邻音高。
- **自动演奏与跟练**　先听一遍完整旋律，再跟着提示逐步练习。想马上试试，可以从 [Moonlit Current](#试奏-moonlit-current) 开始。

**完整版已包含演奏所需的采样、字体和界面素材。** 用 Godot 4.4.1 打开 `project.godot`，等待首次导入完成，按 F5 即可试奏。

> 本项目所附的《原神》相关素材仅用于玩家二次创作和技术交流。项目的 GPLv3 许可适用于源代码，不涵盖第三方美术、录音、音乐、字体或商标。来源和署名不代表已获再分发许可。

## 2.0.3 更新

- 变调优先使用最接近目标音高的原始采样，超出音域时分配多个邻近采样。切换音源时保留自动演奏进度和全局效果器。
- 支持延音踏板、一键和弦、数字谱八度简写、错字定位和 MIDI 变调标记。新增压缩效果器和屏幕安全边距。
- 主界面按 Esc 打开设置，选择音源时按空格确认。纯净演奏时，轻点右上方空白处显示「恢复界面」，也可以按 Esc 退出。
- 移动端原生选图代码位于 `tools/mobile`。Android 导出前用 `android.py` 生成模板。iOS 使用独立副本和 Godot 4.8 导出，部署目标设为 iOS 15，编译前执行 `bash tools/mobile/ios.sh <包含 dummy.swift 的目录>`，接入相册和乐谱文件选择器。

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

进入演奏界面，试按 A、S、D、F。打开乐谱编辑器，粘贴下列练习，选择自动演奏或跟练。方括号中的键同时按下，短横线占一格休止。开启「空格停顿」时，空格也会影响节奏。每个 `~` 让前一个音或和弦再保持一格，例如 `[AS]~~D` 在第三格结束后才弹 D，不会反复触发和弦。全角 `～` 和 `〜` 也可用。括号里的 `(~50)` 仍用于设置音长百分比。

- 点「延音」切换持续踩下或松开，键盘默认按住空格延音，松开即释放。纯净模式隐藏按钮，保留快捷键与踏板状态。自然衰减的采样仍会逐渐消失。
- 在「键盘映射」中把多个琴键设为同一个键就能一键弹和弦，每个琴键保留一个映射。变调与延音各自使用独立快捷键。
- 在「选择音源」中可选沃雅妮莎。手动和自动演奏都支持多音合唱。
- 数字谱中，`+1`、`1`、`-1` 分别表示高、中、低音 1，其他数字同理。原有上下点写法继续可用。`1-2` 中间休止一格，`1 -2` 接低音 2，`[-1 1 +1]` 同时演奏三个八度。括号里的 `(+1)` 和 `(-1)` 仍是变调标记。
- 效果器的「压缩」可选轻柔均衡、和弦控制、柔和人声、鼓点瞬态。「原声直通」关闭全部效果。切换乐器时旧音按松键方式衰减，保留全局效果器设置和演奏进度。
- 自动演奏期间可临时移调，后续谱面变调仍会叠加，停止后恢复原调。

```text
(=96)(/2)
ASDF|[AG]-D-|
(+2)ASDF|(!)A---|
```

`(=96)` 设置 BPM，`(/2)` 表示每拍两格，`(+2)` 向上移调两个半音，`(!)` 重置标记。独占一行的长标记可写成 `@bpm 96`、`@grid 2`、`@transpose +2`、`@reset`。支持中文全角括号。

### 记录变调键

`A(^+1)A(^+12)A(^-1)A(^0)A` 在同一个键上依次演奏原音、升 1 个半音、升 13 个半音、升 12 个半音和原音。`(^+1)`、`(^-1)`、`(^+12)`、`(^-12)` 模拟按下半音和八度按钮，`(^0)` 回到谱面起调。长写法如 `@key -12`，需独占一行。标记不占节拍，连续按键会累加，移调范围为 ±24 个半音。旧写法 `(+2)` 直接设定相对起调的偏移量。

导入 MIDI 时，同一时刻的和弦共用一个调号。转换器优先保留原音高，并减少不必要的变调。超出可用音域的和弦可能需要折回八度或取近似音。五线谱上的浅蓝色音符表示当前乐器缺少该键位，自动演奏会跳过它并保留节拍。

## 试奏 Moonlit Current

[示例目录](examples/) 内有一首为测试转谱编写的六轨、六段速度练习曲。三个文件只包含演奏数据，无录音或游戏采样。

1. 选择「跃律琴」，进入乐谱编辑器，关闭「空格停顿」，导入 [Moonlit-Current.mid](examples/Moonlit-Current.mid)，点击自动演奏。
2. [旧版固定调键位谱](examples/Moonlit-Current.txt) 仍可使用。新版 MIDI 转换会插入变调标记，键位可能不同。直接导入这份纯键位文本会丢失 MIDI 的原始起音时间。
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
