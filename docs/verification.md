# 复现与核验

在 macOS 或 Linux 安装稳定版 MoonBit。额外的黑盒检查使用 Python 3.9+ 标准库，JS 测试需要 Node.js，浏览器自测需要 Chrome 或 Chromium。示例运行期间不需要联网或 API 密钥。

```sh
moon version --all
moon fmt --check
moon check --deny-warn
moon build --release
moon test --deny-warn
moon test --target js --deny-warn
moon test --target wasm --deny-warn
moon test --target wasm-gc --deny-warn
moon info && git diff --exit-code -- '*.mbti'
python3 scripts/geodata.py
python3 scripts/map_scene.py --check
python3 scripts/verify.py
python3 scripts/consumer.py
python3 scripts/replay.py
python3 scripts/playground.py
node web/check.mjs
node web/check-map.mjs
node web/check-motion.mjs
python3 scripts/browser.py
```

- Native 有六项额外的命令行参数测试。JS、Wasm GC 和 Wasm 测试可移植的库与 SVG 包。
- [场景回归](../verify_wbtest.mbt)在 64 个密集场景上复跑三种策略。检查同输入、同顺序产生相同结果，且局部移动不丢失已显示的点。另有篡改输出的反例。
- [像素核验](../scripts/verify.py)独立调用编译后的程序，把每个矩形展开成整数像素集合，逐个检查范围与交集。检查四组样例、三种策略、输出 SVG 快照、标准输入和非零失败状态。另对 512 点聚簇样例检查三种策略的像素掩码，覆盖空间索引和局部移动。运行库没有这个开销。
- [空间索引对照](performance.md)在同一输入上比较新旧程序的完整输出。白盒测试还对比候选排除计数、换位结果与扫描路径，并检查重复命中、超大框和核验报错顺序。
- [下游接入](../scripts/consumer.py)用 moon package 生成源码包，在临时目录解压，再把 README 的导入和测试放进另一个模块，在新工作区的四个后端运行。发布后可执行联网检查 `python3 scripts/consumer.py --registry`，在空缓存中安装 moon.mod 指定的版本并运行相同测试。
- [小场景最优解](../optimality_wbtest.mbt)对 120 组六点同优先级输入，在相同的静态候选集上枚举可行位置与跳过分支。当前已选数加剩余点数若不能超过已知最好结果，便提前返回。固定右侧累计 197 个，八方向贪心 446 个，局部调整 473 个，最多能放 492 个。默认策略有 101 组达到最优。此对照不衡量文本美观程度、用户偏好或真实地图的平均效果。

## 地图与部署

- [数据核验](../scripts/geodata.py)离线检查稳定 ID、东京控制点、裁剪和闭环。可选的联网源文件复核见[数据说明](../examples/geo/README.md)。
- [Python 对照](../scripts/map_scene.py)独立计算初始桌面投影。[地图测试](../web/check-map.mjs)逐点比较浏览器输入与对照，核验相机边界、城市定位和连续缩放。关闭地物避让时的初始桌面视口含 52 个城市，固定右侧、贪心、局部换位、密集布局、联合换位的可见数分别为 32、47、48、48、52。这组数值不代表所有视口。
- [工作流](../.github/workflows/stable_check.yml)在主分支推送并通过上述检查后，将通过浏览器测试的单个 HTML 作为 index.html 部署到 [GitHub Pages](https://amarantosy1.github.io/labelflow/)。拉取请求只运行检查。页面不需要地图密钥、后端服务或远程字体。

## 连续帧与浏览器

[平移测试](../scripts/replay.py)用 5 像素步长向左移 80 像素再返回，共 33 帧。每一步都用独立像素掩码检查历史布局，并确认当前帧独立布局可见的 ID 仍然全部可见。按各自轨迹的相邻帧可见 ID 交集计数。港区样例中独立布局换向 18/702，旧版 `--previous` 换向 9/702。该数字衡量换向，不包含平移产生的绝对位移。

[动态评测](motion.md)增加了 `--track` 路径，港区同轨迹换向 5/702。CI 对比 12 条轨迹的独立、方向恢复与跟随结果，另检查 Native 与 JS 跟随报告一致、锁定与 SVG 输出。

[JS 接口测试](../web/check.mjs)对比四个场景各五种策略的完整 Native 与 JS 结果，并检查错误输入和方向恢复。[浏览器测试](../scripts/browser.py)在临时浏览器配置中打开离线文件，核对 360 与 1280 像素视口的可见率、侧栏切换时锁定与历史的保留、场景切换、固定禁放区、评测入口、回放进度和结果摘要。[拖动回归](../web/check-pan.js)在 Chrome 中使用合成指针事件，替代浏览器的指针捕获和帧调度，读取实际 SVG 元素位置，检查跟手位移、松手、取消、边界反向、轻点定位、文字节点复用与非地图画布拖动。真实指针捕获还需在页面上实拖验证。演示生成器从本机工具链读取核心库许可和 NOTICE 并随 HTML 分发。

## 亲手改一处输入

```sh
moon run cmd/labelflow -- examples/scatter.json --strategy greedy
moon run cmd/labelflow -- examples/scatter.json --strategy repair
moon run cmd/labelflow -- examples/scatter.json --compare > scatter-review.svg
```

观察左上角的 R17、R18。贪心先在 R17 右侧放文字，占用了 R18 唯一可行的区域。局部调整把 R17 移到右下角，两个标签都能显示。将 R18 的优先级改为 10 再试，检查原来必须移动的标签是否还会挡住 R18。

故意传入重复 ID，命令应以非零状态退出，并指出出错的点。以下输入无需修改仓库文件。

```sh
echo '{"width":80,"height":60,"obstacles":[],"points":[{"id":"a","text":"A","x":8,"y":8,"w":12,"h":10,"priority":1},{"id":"a","text":"B","x":9,"y":9,"w":12,"h":10,"priority":1}]}' | moon run cmd/labelflow -- -
```

## 核验 GeoJSON 导入

1. 在桌面打开「导入 GeoJSON」，选择 [stations.geojson](../examples/stations.geojson) 或点「填入站点示例」。保留字段 `name`，导入后应显示 20 个点。固定右侧显示 12 个标签，局部换位显示 18 个，密集布局和联合换位均显示 19 个。
2. 放大并平移，重新打开导入框，把字段改为 `station`。应看到 `features[0].properties.station`，取消后视图保持原样。切换到日本城市，确认地理背景恢复。再回到「我的数据」，确认站点仍可用。
3. [地图测试](../web/check-map.mjs)比对初始桌面场景的五种策略与 CLI 完整报告。[浏览器测试](../scripts/browser.py)在窄屏验证导入、拖动、错误恢复、自定义字段、文本转义和西经南纬显示。

## 验证地物避让

1. 打开「日本城市」，清除锁定，选择默认的「联合换位」，回到初始视图。桌面布局为 760 × 480，关闭地物避让时显示 52/52，27 个橙框标出与全部保护区相交的标签。
2. 切到「机场与水系」，可见 52/52，在该保护范围内压盖数从 9 降到 0。切到「含铁路」，可见 51/52，压盖数从 27 降到 0。避让范围不同，压盖基准也不同。
3. 定位东京并斜向拖动，确认铁路、河流、机场与城市点同步平移。若无法放下标签，检查选中圆环和定位栏提示。放宽保护范围应重新布局并保留视口。
4. `node web/check-map.mjs` 从底图矢量线段、湖泊内外关系和机场实际符号范围独立复核 75 份报告，覆盖桌面、窄屏、导入、连续移动、定位和五种策略。自动化浏览器检查三档开关与橙框数量。

在有中文字体的环境运行 `python3 scripts/browser.py --preview`，浏览器回归通过后会从离线 HTML 生成 `_build/japan.png`。检查布局与数字后可用于更新 README 的 `docs/japan.png`。

## 为什么只能显示 51 个地名

仅限 760 × 480 日本初始视口、含铁路、当前字框和七档八方向候选。[地图测试](../web/check-map.mjs)中的 `verifyDesktopBound` 从点坐标和地物保护区独立重建酒田与鹤冈的候选。即使忽略其他所有文字框和引线，保留点保护区，两个城市仍然无法同时标注。

酒田有 6 个静态可行位置，鹤冈有 12 个。对 72 对位置按顺序排除，34 对文字框重叠，25 对长引线碰到另一文字框，剩余 13 对连接线相交。因此最多显示 51 个。联合换位得到 51 个，经几何核验达到该上限。此结论不涵盖其他视口或引线长度最优性。

## 验证密集布局与锁定

1. 桌面初始视图选择「含铁路」。依次切到局部换位、密集布局和联合换位，确认可见数为 40、45、51。最后一步新增 6 个浅绿色标签。定位东京到 4 倍，三种策略分别显示 8、10、10 个。窄屏初始视图分别显示 23、25、29 个。
2. 切回桌面初始视图，点东京的文字框。蓝色锁定标签应在点位东侧，间距为 64 像素。从文字框开始拖动，不应误解锁。向右拖至文字框越界、点位仍在视口内，锁定栏应提示「受阻」。回到初始视图确认恢复，点锁定栏里的名字解除锁定。
3. 从隐藏列表锁定一个点，观察该点先于普通标签选位。切换到局部换位再返回，锁定应恢复。导出 JSON 检查 `locks` 数组。导入站点后不应带入日本城市的锁定。
4. [引线测试](../web/check-map.mjs)对整数端点的水平、竖直及 45 度线段，按半像素间隔枚举可能的交点。另用线段裁剪检查长引线与其他文字框和点保护区的相交情况。站点样例还对照 CLI 和 JS 的锁定报告，核对 SVG 端点。

## 手动检查地图拖动

1. 进入日本城市初始视图，按住空白区域斜向拖动。海岸线、城市点和原有标签应同步平移，平移读数跟随变化。拖动期间新进入的城市先显示圆点，松手后再计算文字位置和统计。拖动中的临时视图不计入换向次数。
2. 从圆点开始拖动并在地图外松手，移动鼠标确认视图不再跟随。单击同一圆点则应定位到 4 倍视图。将已选城市拖出视口后，定位栏应复位。
3. 拖到地图边界后反向少量移动，地图应立即响应。回到初始视图并检查桌面默认策略在「含铁路」、无锁定时显示 51/52。窄屏会使用不同视口。
