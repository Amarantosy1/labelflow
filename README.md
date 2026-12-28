# LabelFlow

[![CI](https://github.com/Amarantosy1/labelflow/actions/workflows/stable_check.yml/badge.svg)](https://github.com/Amarantosy1/labelflow/actions/workflows/stable_check.yml) [![Apache-2.0](https://img.shields.io/badge/license-Apache--2.0-blue)](LICENSE)

[Mooncakes 0.2.0](https://mooncakes.io/docs/Amarantosy1/labelflow@0.2.0) · [下载离线演示](https://github.com/Amarantosy1/labelflow/releases/download/v0.2.0/LabelFlow.html) · [复现与核验](docs/verification.md)

**Deterministic point-label placement for MoonBit.** Supply coordinates, priorities and measured label sizes. Get collision-free boxes, anchor directions and a reason for every omitted label. The portable core and SVG renderer use only the MoonBit standard library.

LabelFlow 帮散点图、地图和工程图安排文字位置。下面的两张图使用同一组点、相同文字尺寸与禁放区。左图只尝试右侧，右图允许八个方向并对被挡住的标签做局部调整。空心圆表示点仍在，但放不下标签。

![同一组港区地标，可见标签由 13 个增加至 22 个](examples/harbor.svg)

## 先试一下

下载上方的 `LabelFlow.html`，用现代浏览器打开。演示文件内含由 MoonBit 编译的布局引擎和三个自制场景。也可以在仓库根目录运行 `python3 scripts/playground.py`，打开生成的 `_build/LabelFlow.html`。从源码生成需要 MoonBit 和 Python 3.9+。

1. 选港区地图，保持默认策略和「尽量沿用上一帧方向」，点击「回放 33 帧」。港区向左平移 80 像素再返回，图例固定。连续两帧都可见的 702 对标签中，独立布局换向 18 次，沿用历史方向时换向 9 次。
2. 选散点图，在八方向贪心和局部换位间切换。左上角由只显示 R17 变为同时显示 R17 和 R18。
3. 选电路板，查看禁放区和隐藏原因。点击「导出 JSON」，可将这次的可见方向交给命令行继续使用。

## 大规模标注

当前源码已加入稀疏网格索引，API 和输入格式保持兼容。5,000 点的均匀分布样例中，默认策略仍放下 3,188 个标签，本机 Native 命令行耗时中位数从 v0.1.0 的 628 毫秒降至 28 毫秒。该结果包含输入、核验和输出，取决于机器和点的分布。[完整数据与复现步骤](docs/performance.md)

## 从源码运行

安装 [MoonBit 稳定版](https://www.moonbitlang.com/download/)，使用支持 Native 的环境。请使用 moonc 1.0.0-rc3 或更新版本。命令行程序依赖标准库 async/fs，核心库也支持 JS、Wasm 和 Wasm GC。

```sh
git clone https://github.com/Amarantosy1/labelflow.git
cd labelflow
moon version --all
moon check --deny-warn
moon build --release
moon test --deny-warn
moon run cmd/labelflow -- examples/harbor.json --compare > comparison.svg
moon run cmd/labelflow -- examples/scatter.json
```

用浏览器打开 `comparison.svg`。最后一条命令输出 JSON，预期显示 18 个点中的 16 个。把输入换成自己的文件，或用 `-` 从标准输入读取。默认输出到标准输出，输入无效时向标准错误输出原因并以非零状态退出。

```sh
moon run cmd/labelflow -- examples/board.json --strategy greedy --svg > board.svg
moon run cmd/labelflow -- - --strategy right < examples/scatter.json
```

| 自制样例 | 点数 | 仅右侧 right | 八方向 greedy | 默认 repair |
|---|---:|---:|---:|---:|
| [港区地标](examples/harbor.json) · [对照图](examples/harbor.svg) | 25 | 13 | 22 | 22 |
| [散点标注](examples/scatter.json) · [对照图](examples/scatter.svg) | 18 | 4 | 15 | 16 |
| [电路板说明](examples/board.json) · [对照图](examples/board.svg) | 7 | 4 | 6 | 6 |

## 连续两帧

命令行可以从上一个报告读取方向。下面将港区地标整体左移 20 像素，禁放区保持不动。命令在仓库根目录运行，输出为 `frame1.json` 和 `frame2.svg`。

```sh
moon run cmd/labelflow -- examples/harbor.json > frame1.json
python3 -c 'import json; s=json.load(open("examples/harbor.json")); s["points"]=[dict(p,x=p["x"]-20) for p in s["points"]]; print(json.dumps(s))' | moon run cmd/labelflow -- - --previous frame1.json --svg > frame2.svg
```

省略 `--svg` 就能获得可继续传入下一帧的 JSON。完整语法为 `FILE|- [--strategy right|greedy|repair] [--previous REPORT.json] [--svg]`。另有独立的 `FILE|- --compare` 用于静态对比。历史报告只读取 `placed` 中的 `id` 和 `anchor`，忽略旧坐标。新增或离开视口的点无需保留历史。固定右侧策略始终只尝试右侧。

## 输入与输出

```json
{
  "width": 160,
  "height": 90,
  "obstacles": [{"x": 102, "y": 10, "w": 40, "h": 24}],
  "points": [
    {"id": "p", "text": "Port", "x": 32, "y": 45, "w": 40, "h": 18, "priority": 2}
  ]
}
```

- 所有示例字段均必填。坐标和尺寸采用整数像素，原点在左上角，向右、向下递增。视口和矩形宽高范围为 1 至 10,000,000。点须在视口内，禁放区须完整位于视口内。
- 每个点有唯一的 `id` 和单行 `text`。调用方提供含留白的文字框 `w`、`h`。优先级越大越先布局，同级按输入顺序排列。允许重合点。所有点都保留 10×10 像素保护区。
- `placed` 中的每一项给出 `id`、罗盘方向 `anchor` 和矩形 `rect`。`hidden` 列出未显示的 ID 与原因。两组各自保留输入顺序。`visible` 统计可见数，`total` 统计输入总数。
- `outside` 表示候选全部越界，`obstacle` 表示全部被禁放区挡住，`marker` 表示全部会覆盖数据点。`mixed` 表示多种静态限制共同排除了全部候选。`conflict` 表示剩余位置均与已有标签冲突。
- 文字框可以接触边界，不能有正面积重叠。SVG 是几何结果的预览，会按输入宽度拉伸文字。正式绘图时建议在目标字体与缩放级别下测量文字再调用布局。算法不处理旋转标签、字体解析、地理投影或引线交叉。

## 作为库调用

在已有 MoonBit 模块内运行 `moon add Amarantosy1/labelflow@0.2.0`，将以下导入加入调用包的 `moon.pkg`。将后面两段测试写入同目录下的 `placement_test.mbt`，运行 `moon test`。也可以使用本地工作区，见[离线消费测试](scripts/consumer.py)。

```moonbit
import {
  "Amarantosy1/labelflow" @flow,
  "Amarantosy1/labelflow/svg",
}
```

```moonbit
test "place and draw a landmark" {
  let scene : @flow.Scene = {
    width: 160, height: 90, obstacles: [],
    points: [{ id: "p", text: "Port", x: 32, y: 45, w: 40, h: 18, priority: 2 }],
  }
  let plan = scene.checked_layout()
  assert_eq(plan.placed.length(), 1)
  assert_eq(plan.placed[0].rect.x, 38)
  assert_true(@svg.render(scene).contains("Port"))
}
```

下面把地标从右边界移到中间。两个方向现在都能放下文字，保留西侧可以少跳动一次。

```moonbit
test "keep a direction after moving the point" {
  let before : @flow.Scene = {
    width: 120, height: 80, obstacles: [],
    points: [{ id: "p", text: "Port", x: 110, y: 40, w: 30, h: 14, priority: 1 }],
  }
  let previous = before.checked_layout()
  let after = { ..before, points: [{ ..before.points[0], x: 60 }] }
  assert_true(after.checked_layout().placed[0].anchor is E)
  let frame = after.relayout(previous.anchors())
  assert_true(frame.placed[0].anchor is W)
  assert_eq(frame.placed[0].rect.x, 24)
}
```

[公开接口](pkg.generated.mbti) · [设计与扩展](docs/design.md) · [复现与核验](docs/verification.md)

## 来源与许可

核心算法和三组样例为本仓库原创，按 [Apache-2.0](LICENSE) 开源。项目骨架由官方 `moon new` 生成。产品调研参考了 [ggrepel](https://github.com/slowkow/ggrepel)（GPL-3.0）的散点标注场景与 [MapLibre Style Spec](https://github.com/maplibre/maplibre-style-spec)（[仓库许可说明](https://github.com/maplibre/maplibre-style-spec/blob/main/LICENSE.txt)）的多锚点概念，未复制其代码、图片或数据。AI 辅助用于方案讨论、代码实现、测试和文档。可通过提交历史和独立核验脚本检查各阶段成果。
