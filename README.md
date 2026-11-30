# Astro Explorer

基于真实天文数据的三维星空探索程序。当前交付为 0.1 恒星观测原型。

## 运行

使用 Godot 4 打开 `project.godot`，按 F5。已在 Windows / Godot 4.7.2 Compatibility 渲染器上检查启动。本机配有 runtime 时可以双击 `Start.cmd`。

点击窗口捕获鼠标，Esc 释放。WASD 平移，空格/Ctrl 升降，滚轮调整速度，R 返回太阳位置，F 查看准星附近恒星，+/- 调整极限星等。

## 已实现

- 从 HYG 4.1 筛选 17,163 颗恒星，条件为 V 星等 <= 7 或距离小于 20 pc，排除太阳。
- 批量 GPU 星点绘制，依据观测位置调整恒星方向及距离星等。
- 恒星信息查询、自由移动、回到原点和显示星等调整。
- 赤道坐标采用 J2000.0，赤经单位为小时，赤纬为度，距离为秒差距。

## 数据来源与许可

数据来自 David Nash / Astronexus 的 [HYG Database 4.1](https://github.com/astronexus/HYG-Database/tree/main/hyg)。`data/stars.json` 是其经过筛选、字段转换的衍生数据，依照 CC BY-SA 4.0 提供，许可链接见 `data/HYG-LICENSE.md`。JSON 元数据记录源地址及下载文件 SHA-256。

重新生成数据使用 `python tools/build_catalog.py`，也可传入本地 HYG CSV 路径。预处理脚本仅依赖 Python 标准库。

## 当前精度与范围

已接入 NASA/JPL DE440s 地月位置缓存。时间控件下显示随模拟 UTC 更新的地月距离与日地距离，覆盖 2026-11-01T00:00:00Z 至 2027-01-01T00:00:00Z，超出覆盖范围显示提示。当前尚未绘制太阳系天体。

缓存使用 J2000 坐标，单位 km 和 km/s，几何位置修正选项为 NONE。太阳作为日心原点，地球使用日心位置，月球使用地心位置，避免大数相减损失距离精度。每小时缓存位置与速度，运行时以标量双精度执行三次 Hermite 插值。Python 生成时使用 SPICE 将 UTC 转为 ET；本缓存覆盖期没有闰秒插入，扩展到跨闰秒区间前需要重新设计时间索引。

重建方式为安装 `tools/requirements-ephemeris.txt` 中依赖，下载 [DE440s](https://naif.jpl.nasa.gov/pub/naif/generic_kernels/spk/planets/de440s.bsp) 和 [naif0012.tls](https://naif.jpl.nasa.gov/pub/naif/generic_kernels/lsk/naif0012.tls) 到同一个目录，运行 `python tools/build_ephemeris.py <内核目录>`。数据归属 NASA/JPL NAIF，JSON 保存两份内核的 SHA-256。原始内核不纳入 Git。

生成器在每个采样区间的 1/4、1/2、3/4 位置与 SPICE 直接计算比较，最大误差为日地约 0.006 m、地月约 0.016 m。这是当前缓存插值与同源 SPICE 的偏差，不代表星历绝对天文精度或独立来源验证。Godot 回归命令为 `godot --headless --path . --script tests/test_ephemeris.gd`，核对缓存外时刻拒绝、覆盖端点及 SPICE 参考点。

右上角提供 UTC 日期设置、暂停和 1/60/3600/86400 倍时间速度。日期输入采用 `YYYY-MM-DDTHH:MM:SSZ`，接受 1900–2100 年有效日期。Esc 释放鼠标后操作控件。模拟时钟位于 `astronomy/simulation_clock.gd`，使用 POSIX 秒，拒绝闰秒标签。当前时间控制尚未驱动星体运动；接入 SPICE 时需要另行转换 UTC 到 ET，不能直接将 POSIX 秒视作 TT/TDB。输入范围是界面约束，不代表未来星历覆盖范围。

时间回归测试使用 `godot --headless --path . --script tests/test_clock.gd`，覆盖 Unix 起点、闰年、暂停、倍率、非法输入不修改状态和负时间戳。

模拟时间运行到 1900-01-01 或 2100-12-31 最后一秒时会停在边界并自动暂停，界面同步显示暂停状态。重新设置日期后可取消暂停继续。时钟会拒绝非有限步长、倍率及乘法溢出，避免损坏时间状态；回归检查覆盖边界越界、恰好到达边界、恢复运行及无效数值。

恒星位置固定在 J2000 历元。原点是太阳邻域星表参考位置，当前没有地面或月面观测、恒星自行、光行时、大气或银河背景。地月星历已接入距离面板。距离小于 100000 pc 且大于零标记为有目录距离，此标记并不代表高精度测量。缺失/存疑距离的条目保留固定天空方向。

颜色由 B-V 做近似插值，点大小和亮度采用显示映射。恒星点代表观测光点，接近恒星时没有实体表面。当前使用 float32 GPU 坐标，适用于星表探索原型，跨尺度近距离精度留待后续实现。

## 验证

`python -m unittest discover -s tests -v`

`godot --headless --path . --script tests/test_observation.gd`

观测计算已抽取到 `astronomy/star_observation.gd`。F 查询按当前位置的视星等筛选候选，界面同时显示目录星等与观测星等。8 项 Godot 回归检查覆盖暗星遮挡查询、移动后星等变化、阈值边界、背向目标及未知距离处理。CPU 与 Shader 的距离下限和星等公式仍需要保持同步，尚未完成 GPU 数值输出对照。

测试涵盖坐标轴、全部条目赤经赤纬反算、唯一 ID、天狼星坐标和解析视差示例。尚未完成独立星历对照。

## 开发顺序

1. 真实恒星观测原型及数据验证。
2. 统一时间与观测者计算模块，接入太阳、地球、月球星历。
3. 月面位置、地平线和月球视角的地球相位。
4. 地月空间连续移动和多尺度精度。
5. 恒星数据分块、后台加载与大规模性能测试。
