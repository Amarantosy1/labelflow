# LabelFlow

[![CI](https://github.com/Amarantosy1/labelflow/actions/workflows/stable_check.yml/badge.svg)](https://github.com/Amarantosy1/labelflow/actions/workflows/stable_check.yml) [![Apache-2.0](https://img.shields.io/badge/license-Apache--2.0-blue)](LICENSE)

**[打开标注实验室](https://amarantosy1.github.io/labelflow/)** · [Mooncakes 0.2.0](https://mooncakes.io/docs/Amarantosy1/labelflow@0.2.0) · [旧版离线演示 0.2.0](https://github.com/Amarantosy1/labelflow/releases/download/v0.2.0/LabelFlow.html) · [复现与核验](docs/verification.md)

**Deterministic point-label placement for MoonBit.** Supply coordinates, priorities and measured label sizes. Get collision-free boxes, anchor directions and a reason for every omitted label. The portable core and SVG renderer use only the MoonBit standard library.

LabelFlow 帮地图、散点图和工程图选择标签位置。在日本城市的桌面初始视口中，保护机场、河湖和铁路后，固定距离局部换位显示 40/52 个地名，密集布局显示 45/52 个，联合换位显示 **51/52** 个。没有文字框进入保护区。酒田与鹤冈无法同时放下，[逐对枚举](docs/verification.md#为什么只能显示-51-个地名)证明 51 是这个视口在当前候选集和约束下的上限。

[![日本城市标注与地物避让](docs/japan.png)](https://amarantosy1.github.io/labelflow/)

## 先试一下

打开[交互演示](https://amarantosy1.github.io/labelflow/)。浏览器在本地运行 MoonBit 编译的布局和投影引擎，地图数据与程序打包在一起，不请求外部瓦片。也可以在仓库根目录运行 `python3 scripts/playground.py`，离线打开生成的 `_build/LabelFlow.html`。生成文件需要 MoonBit 和 Python 3.9+。地图功能在主分支和 Pages 上提供，0.2.0 发行包只包含此前的三个场景。

顶部切换场景，工具栏可定位、缩放和进入「动态评测」。在桌面点击工具栏最右侧的侧栏按钮可放大画布，锁定、视口和统计保持不变。窄屏下地物避让位于地图下方，其余设置在评测面板之后。圆环显示当前视口的可见标签比例，视口内无点时显示「—」。

先在「可见标签」下交替点「密集布局」和「联合换位」。浅绿色标出联合换位多显示的地名，空心圆表示隐藏点。初始桌面视图多显示 6 个地名，平均引线从 10.8 增至 12.6 像素。数字包含短连接和斜线，按实际线段长度取平均。切换保留视口和锁定，重置跟随历史与统计。

1. 在「日本城市」将「地物避让」切到「关闭」，橙框表示标签进入保护区。依次选择「机场与水系」「含铁路」观察变化。点击「隐藏原因」里的城市，地图会定位并放大到 4 倍。也可以从列表中选择东京，拖动或用方向键平移，用加减按钮调整缩放。窄屏采用独立视口，可见数量会变化。
2. 选「模拟港区」，保持默认策略和「稳定跟随点位」，在「动态稳定性」选择「平移往返」，点击「回放 33 帧」。港区向左平移 80 像素再返回。连续两帧都可见的 702 对标签中，独立布局换向 18 次，跟随布局换向 5 次。
3. 选散点图，在八方向贪心和局部换位间切换。左上角由只显示 R17 变为同时显示 R17 和 R18。
4. 选电路板，查看斜纹禁放区和隐藏原因。浅色走线只作示意。拖动画布或用方向键平移，缩放时禁放区保持原位。点击「导出 JSON」，可将可见标签的方向和间距交给命令行继续使用。
5. 点「导入 GeoJSON」→「填入站点示例」→「导入并布局」，也可以选择文件或粘贴内容。「我的数据」在离线地理底图上显示自己的点位，可拖动、定位、切换策略和导出布局报告。数据仅在页面内处理，切换场景会保留，刷新后清除。浏览器限制为 2 MiB 和 1,000 个点，导入失败保留原视图。

### 动态稳定性

所有场景都能回放平移和缩放。点击工具栏的波形图标可跳到回放控件。开启跟随后，表格下方会列出与独立布局相比的跳变和闪烁变化。试试日本城市的「缩放往返」。窄屏默认设置下，独立布局跳变 298 次，跟随布局跳变 95 次，单帧闪烁从 50 次降至 14 次。桌面跳变从 332 次降至 45 次，闪烁从 0 次增至 2 次。回放期间暂停浅绿色对比高亮，结束或停止时恢复。统计已扣除点位本身的移动，单次相对位移达到 12 个逻辑像素计一次跳变。

[18 条轨迹的评测与复现](docs/motion.md)还比较了旧版仅沿用方向的策略。跟随功能在主分支和 Pages 提供，Mooncakes 0.2.0 仍使用旧接口。

### 锁定重要标签

在「日本城市」或「我的数据」使用「联合换位」或「密集布局」。点击文字框锁定位置，标签变蓝。拖动和缩放时，它会保持相对点位的方向和像素间距。也可以先定位城市再点「锁定当前」，或在「隐藏原因」中点「锁定」，让该点优先选位，首次放下后固定。

- 遇到边界、其他点、受保护地物或更早的锁定，原位置可能无法使用。锁定栏会显示「受阻」或「视口外」，回到可用位置时自动恢复。优先保留重要标签有时会减少普通标签的可见数。
- 再点文字框或锁定栏中的名字即可解锁。切到固定距离策略时暂停锁定，切回上述任一策略后恢复。两张地图分别保存锁定，重新导入会清除上一批导入点的锁定，刷新页面会清空全部锁定。可提前导出 JSON 保存。

## 从经纬度到标签

[区域数据](examples/geo/README.md)包含 Natural Earth 收录的 69 个日本城市点及周边陆地与湖泊。独立的 [geo 包](geo/pkg.generated.mbti)通过 `@geo.project(longitude, latitude)` 将经纬度转换为归一化 Web Mercator 坐标。演示在缩放时保持文字尺寸不变，裁掉视口外的点，以 Natural Earth 的稳定 ID 关联历史方向与间距。日本城市和导入点位共用[离线底图](examples/geo/README.md)，包含全球陆地、湖泊、河流、机场及东亚部分区域的铁路。交通地物和河流按比例尺取舍，悬停在机场符号上可查看名称。单点导入采用区域视图，密集点集放大至街区尺度时底图可能缺少细节。地图经过概化，不能用于导航。

### 地物避让

| 日本城市初始桌面视口 | 固定右侧 | 八方向贪心 | 局部换位 | 密集布局 | 联合换位（地图默认） | 联合换位进入保护区的标签 |
|---|---:|---:|---:|---:|---:|---:|
| 关闭 | 32 | 47 | 48 | 48 | 52 | 27（按全部地物检查） |
| 机场与水系 | 26 | 42 | 45 | 48 | 52 | 0（只检查机场与河湖） |
| 含铁路（默认） | 15 | 37 | 40 | 45 | 51 | 0（按全部地物检查） |

联合换位从密集布局出发，每次协调最多三个标签。先尝试增加可见数，再尝试缩短总线长，始终保留原有可见点位。引线可能随可见数增加而变长。密集布局先用 6 像素间距尝试八个方向，再为未放下的标签尝试 12、18、26、36、48、64 像素。外移引线避开其他文字框、点位保护区和连接线。所有候选都受阻时保留点位，隐藏文字。保护范围不包括海岸线，点位和引线仍可与底图相交。统计按标签计数，同一标签碰到多处地物只计一次。详情见[实现说明](docs/design.md)和[复现步骤](docs/verification.md)。

网页从当前视口生成保护区。CLI 的 `--geojson` 只导入点数据，调用库时可通过 `@geo.Features::obstacles` 将屏幕坐标下的地物转换成 `Scene.obstacles`。以下命令可复核关闭避让时初始桌面视口的布局。使用 [预投影输入](examples/japan.json) 即可复现，无需下载原始数据。

```sh
moon run cmd/labelflow -- examples/japan.json --strategy right
moon run cmd/labelflow -- examples/japan.json --strategy greedy
moon run cmd/labelflow -- examples/japan.json
moon run cmd/labelflow -- examples/japan.json --strategy joint --svg > japan.svg
```

### 导入自己的 GeoJSON

在主分支根目录运行下面的命令。[虚构站点样例](examples/stations.geojson)包含 20 个点，默认布局可见 18 个。

```sh
moon run cmd/labelflow -- examples/stations.geojson --geojson > stations.json
moon run cmd/labelflow -- - --geojson --label name --compare < examples/stations.geojson > stations.svg
```

支持单个 Feature 或非空 FeatureCollection，几何类型限 Point。坐标按 WGS84 的经度、纬度排列，可选的第三个高度值会被忽略。默认读取 `properties.name` 的单行文本，可用 `--label` 换字段。`properties.priority` 是可选的 32 位整数，默认 0，数值越大越优先。ID 依次取顶层 Feature 的 `id`、`properties.id`、从 1 开始的 `point-序号`。跨帧输入请提供稳定且唯一的字符串或安全整数 ID。重复 ID 或非法点会让整次导入失败，错误中的数组下标从 0 开始。

`@geo.parse_geojson` 默认最多读取 100000 个点。`@geo.fit_points` 用 Web Mercator 等比取景，自动处理跨日期变更线的点集，返回默认 760 × 480 的 `scene` 和保留小数的像素位置 `positions`。标签宽度按字符估算。CLI 每次根据整份数据重新取景，需要固定视口时可直接使用下方的像素场景格式。

## 大规模标注

在 Natural Earth 的 7,342 个真实地点上，世界投影边长为 8,192 像素时，联合换位比密集布局多显示 230 个地名（3,138 → 3,368）。本机 Native 命令行耗时中位数从 137 ms 增至 174 ms。[三个比例尺的完整对照和复现方法](docs/performance.md#真实地点的联合换位基准)

核心使用稀疏网格索引。5,000 点的均匀分布样例中，默认 repair 策略放下 3,188 个标签，本机 Native 命令行耗时中位数从 v0.1.0 的 628 毫秒降至 28 毫秒。该结果包含输入、核验和输出，取决于机器和点的分布。[完整数据与复现步骤](docs/performance.md)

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

| 场景 | 点数 | 仅右侧 right | 八方向 greedy | 默认 repair | 密集 dense | 联合 joint |
|---|---:|---:|---:|---:|---:|---:|
| [日本城市，关闭地物避让](examples/japan.json) | 52 | 32 | 47 | 48 | 48 | 52 |
| [港区地标](examples/harbor.json) · [对照图](examples/harbor.svg) | 25 | 13 | 22 | 22 | 23 | 25 |
| [散点标注](examples/scatter.json) · [对照图](examples/scatter.svg) | 18 | 4 | 15 | 16 | 17 | 18 |
| [电路板说明](examples/board.json) · [对照图](examples/board.svg) | 7 | 4 | 6 | 6 | 7 | 7 |

## 从命令行锁定站点

主分支的命令行和库默认仍使用 `repair`。选择 `dense` 或 `joint` 后，报告为每个可见标签增加轴向间距 `gap` 和引线端点 `leader`。对角线的横纵偏移都等于 `gap`。以下示例显示 19/20 个站点，再从报告读取锁定并生成 SVG。

```sh
moon run cmd/labelflow -- examples/stations.geojson --geojson --strategy dense --locks examples/stations-locks.json > locked.json
moon run cmd/labelflow -- examples/stations.geojson --geojson --strategy dense --locks locked.json --svg > locked.svg
```

[锁定文件](examples/stations-locks.json)按数组顺序预留位置。`{"id":"S08","anchor":"N","gap":36}` 要求在点位正上方 36 像素处显示，`{"id":"S09"}` 则在每帧优先选择最近可用位置。可将带 `locks` 数组的网页或 CLI 报告传给 `--locks`。点位 ID 和视口应与目标场景对应。锁定支持 `dense` 和 `joint`，可与 `--track` 或 `--previous` 同用。

主分支库提供 `Scene::dense_candidates`、`Scene::locked_layout` 和 `Scene::leader_report`。审计时向 `Scene::verify` 传入对应的 `strategy=Dense` 或 `strategy=Joint` 和同一组 `locks`。从 0.2.0 迁移时，请检查枚举的穷举匹配，新增分支为策略 `Dense`、`Joint` 和隐藏原因 `Locked`。

## 连续两帧

命令行可以从上一个报告读取方向与间距。下面将港区地标整体左移 20 像素，禁放区保持不动。命令在仓库根目录运行，输出为 `frame1.json` 和 `frame2.svg`。

```sh
moon run cmd/labelflow -- examples/harbor.json > frame1.json
python3 -c 'import json; s=json.load(open("examples/harbor.json")); s["points"]=[dict(p,x=p["x"]-20) for p in s["points"]]; print(json.dumps(s))' | moon run cmd/labelflow -- - --track frame1.json --svg > frame2.svg
```

省略 `--svg` 就能获得可继续传入下一帧的 JSON。完整语法为 `FILE|- [--geojson [--label FIELD]] [--strategy right|greedy|repair|dense|joint] [--locks LOCKS.json] [--track REPORT.json | --previous REPORT.json] [--svg]`。另有独立的 `FILE|- [--geojson [--label FIELD]] --compare` 用于静态对比。

`--track` 按 `placed` 中的 `id`、`anchor` 和 `gap` 跟随点位，省略间距时按 6 像素处理。沿边移动用带符号的方向表示，如 `N+8` 表示在点的上方把文字框向右平移 8 像素。南北侧支持 ±4、±8、±16，东西侧支持 ±4、±8，向下为正，最多移动对应边长的一半。精确锁定可复用这些值。兼容选项 `--previous` 只沿用主方向。两者互斥，均忽略旧坐标。新增或离开视口的点无需保留历史。固定右侧策略始终只尝试右侧。

主分支的 MoonBit `Anchor` 增加了 `Slide(Side, Int32)`。穷举匹配原八个方向的调用方升级时需补充分支。读取报告时优先使用 `rect` 和 `leader` 绘制。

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
- `outside` 表示候选全部越界，`obstacle` 表示全部被禁放区挡住，`marker` 表示全部会覆盖数据点。`mixed` 表示多种静态限制共同排除了全部候选。`conflict` 表示剩余位置均与已有标签或引线冲突。`locked` 表示锁定要求暂时无法满足。
- 文字框可以接触边界，不能有正面积重叠。SVG 是几何结果的预览，会按输入宽度拉伸文字。正式绘图时建议在目标字体与缩放级别下测量文字再调用布局。布局核心不处理旋转标签、字体解析或折线引线。地理投影由独立的 geo 包完成。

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

日本城市和地理轮廓取自 [Natural Earth](https://www.naturalearthdata.com/about/terms-of-use/) 的公有领域数据，详见[数据与重建方法](examples/geo/README.md)。核心算法、模拟港区、散点图及电路板场景为本仓库原创，按 [Apache-2.0](LICENSE) 开源。项目骨架由官方 `moon new` 生成。产品调研参考了 [ggrepel](https://github.com/slowkow/ggrepel)（GPL-3.0）的散点标注场景与 [MapLibre Style Spec](https://github.com/maplibre/maplibre-style-spec)（[仓库许可说明](https://github.com/maplibre/maplibre-style-spec/blob/main/LICENSE.txt)）的多锚点概念，未复制其代码、图片或数据。AI 辅助用于方案讨论、代码实现、测试和文档。可通过提交历史和独立核验脚本检查各阶段成果。
