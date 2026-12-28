# 日本城市与周边陆地

[japan.json](japan.json) 是 [Natural Earth v5.1.2 的 GeoJSON](https://github.com/nvkelso/natural-earth-vector/tree/v5.1.2/geojson) 的区域摘录，原始数据采用[公有领域许可](https://www.naturalearthdata.com/about/terms-of-use/)。Made with Natural Earth.

| 内容 | 数据层 | 处理方式 |
|---|---|---|
| 69 个城市点 | ne_10m_populated_places | 筛选 ADM0_A3 等于 JPN 的记录。保留 NE_ID、NAME_ZH、NAME、SCALERANK 与点坐标。按制图等级和 ID 排序。 |
| 54 个陆地多边形 | ne_50m_land | 拆分多面，按经纬度边框裁剪，保留内环。 |
| 2 个湖泊多边形 | ne_50m_lakes | 与陆地使用同一套裁剪方法。 |

坐标顺序为经度、纬度，单位为度。范围为东经 123° 至 148°、北纬 24° 至 47°。陆地包含周边区域，不绘行政边界。摘录中的城市是制图数据集选点，不能用于统计城市总数。原数据的中英文名称及简繁体差异予以保留。海岸线经过概化，点可能位于简化轮廓的水侧。此示例用于标注测试，不能用于导航。

在仓库根目录运行 `python3 scripts/earth.py --check` 可从固定版本重建并比对。首次运行下载三个上游文件至 `_build/earth/`，核对 SHA-256 后才会处理。不带 `--check` 可重写摘录。日常构建、测试、在线和离线演示均读取已提交的摘录。

## 离线世界底图

[atlas.json](atlas.json) 同样来自上述 Natural Earth v5.1.2，采用公有领域数据。经纬度转为 Web Mercator 后按世界宽度的百万分之一取整，原点在西北角。折线和环按 x、y 交替保存，多边形保留内环。该比例尺适用于区域展示，不能用于街区测量或查询运营中的交通设施。

| 内容 | 上游图层 | 处理方式 |
|---|---|---|
| 陆地、湖泊 | ne_50m_land、ne_50m_lakes | 全球多边形拆分，保留原始顶点 |
| 河流 | ne_10m_rivers_lake_centerlines | 只取 River，跳过空线段，拆分多线，保留 scalerank |
| 机场 | ne_10m_airports | 全球 893 个点，保留制图等级、IATA 代码和中英文名称中的一项 |
| 铁路 | ne_10m_railroads | 保留至少有一个顶点位于东经 115°–148°、北纬 22°–47° 的整条线及制图等级 |

河流和铁路分别按 24 和 12 个投影单位进行 Douglas–Peucker 简化。运行 `python3 scripts/atlas.py --check` 可校验上游文件的 SHA-256 并重建比对，不带 `--check` 时写入摘录。离线 CI 运行 `python3 scripts/geodata.py`，检查几何、端点与羽田机场控制点。
