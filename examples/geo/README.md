# 日本城市与周边陆地

[japan.json](japan.json) 是 [Natural Earth v5.1.2 的 GeoJSON](https://github.com/nvkelso/natural-earth-vector/tree/v5.1.2/geojson) 的区域摘录，原始数据采用[公有领域许可](https://www.naturalearthdata.com/about/terms-of-use/)。Made with Natural Earth.

| 内容 | 数据层 | 处理方式 |
|---|---|---|
| 69 个城市点 | ne_10m_populated_places | 筛选 ADM0_A3 等于 JPN 的记录。保留 NE_ID、NAME_ZH、NAME、SCALERANK 与点坐标。按制图等级和 ID 排序。 |
| 54 个陆地多边形 | ne_50m_land | 拆分多面，按经纬度边框裁剪，保留内环。 |
| 2 个湖泊多边形 | ne_50m_lakes | 与陆地使用同一套裁剪方法。 |

坐标顺序为经度、纬度，单位为度。范围为东经 123° 至 148°、北纬 24° 至 47°。陆地包含周边区域，不绘行政边界。摘录中的城市是制图数据集选点，不能用于统计城市总数。原数据的中英文名称及简繁体差异予以保留。海岸线经过概化，点可能位于简化轮廓的水侧。此示例用于标注测试，不能用于导航。

在仓库根目录运行 `python3 scripts/earth.py --check` 可从固定版本重建并比对。首次运行下载三个上游文件至 `_build/earth/`，核对 SHA-256 后才会处理。不带 `--check` 可重写摘录。日常构建、测试、在线和离线演示均读取已提交的摘录。
