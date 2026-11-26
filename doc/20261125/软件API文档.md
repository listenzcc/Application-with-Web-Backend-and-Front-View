# 软件API文档

**版本**：V1.0
**日期**：2026-11-25
**适用对象**：软件开发与集成人员、系统维护人员
**配套材料**：《搭建仿真动态显示系统说明书》《软件安装使用说明书》《软件操作指南》

---

## 1 文档说明

本文档描述系统的源代码级接口（Application Programming Interface），供需要查看源代码文件与功能的人员使用。内容覆盖：

- **页面路由**：系统对外提供的全部 Web 页面地址及对应处理函数；
- **HTTP 数据接口**：前端页面与后端交换数据所调用的全部接口，包括请求参数与返回结构；
- **后端模块 API**：各源代码文件的公开函数与类，含函数签名和功能说明；
- **数据结构与目录约定**：接口返回中各字段、模拟会话目录的组织方式；
- **配置文件**：系统运行依赖的配置项。

本文档中的函数签名、文件路径与实际源代码一一对应，可直接按路径定位源文件核对。

## 2 系统架构与源代码组织

系统基于 **NiceGUI（Vue.js/Quasar）+ FastAPI + Uvicorn** 构建，数据层使用 SQLite 与 Pandas。整体分为四层：

| 层次 | 位置 | 职责 |
|------|------|------|
| 应用入口层 | `python/main.py` | 全部页面路由、HTTP 数据接口、鉴权中间件、各仿真界面 |
| 业务模块层 | `python/fds/`、`python/fds3d/`、`python/hysplit/`、`python/hysplit_gaussian/`、`python/hysplit_backward/` | CFD 模型（二维/三维）、拉格朗日模型、高斯模型、追溯模型的模拟调度与结果读取 |
| 数据与支撑层 | `python/auth/`、`python/explorer/`、`python/sensors/`、`python/accidents_stats.py`、`python/util/` | 用户权限、气体/化学品数据库、传感器数据、事故统计、会话管理 |
| 前端展示层 | `static/html/`、`static/src/` | 仿真结果查看页（原生 HTML/JS）、等值线计算、地图库 |

源代码目录树：

```
GasExplosion/
├── python/                      # 后端源代码
│   ├── main.py                  # 应用入口：页面路由 + HTTP 数据接口
│   ├── accidents_stats.py       # 事故教育页面图表数据
│   ├── init_auth_db.py          # 权限数据库初始化脚本
│   ├── init_gas_db.py           # 气体库初始化脚本
│   ├── init_chemical_db.py      # 化学品库初始化脚本
│   ├── init_sensors_db.py       # 传感器库初始化脚本
│   ├── auth/                    # 用户认证与权限（RBAC）
│   ├── components/              # 公共页面布局（header/footer/主题）
│   ├── explorer/                # 气体库、化学品库数据访问
│   ├── fds/                     # CFD 模型（二维平面）
│   ├── fds3d/                   # CFD 三维模型（体数据）
│   ├── hysplit/                 # 拉格朗日模型 + 城市监测点
│   ├── hysplit_gaussian/        # 高斯模型
│   ├── hysplit_backward/        # 追溯模型
│   ├── sensors/                 # 传感器数据读写与页面
│   └── util/                    # 会话管理工具
├── static/
│   ├── html/                    # 结果查看页（room/room3d/map 系列）
│   └── src/                     # 共用前端计算模块
├── conf/                        # 配置文件（YAML）
└── data/                        # 气体库、化学品库、事故案例等数据文件
```

## 3 页面路由 API

页面路由分两类：NiceGUI 页面（服务端渲染交互界面）与 FastAPI 静态页（返回注入参数后的 HTML）。

### 3.1 通用页面

| 路由 | 处理函数 | 功能 |
|------|----------|------|
| `/` | `root()` | 系统主页，提供各功能模块导航入口 |
| `/welcome` | `welcome_page()` | 欢迎页，显示登录状态 |
| `/login` | `login(redirect_to)` | 登录页，登录成功后跳回来源页 |
| `/profile` | `profile_page()` | 个人信息页，提供登出操作 |
| `/privilege` | `privilege_page()` | 权限管理页，用户/角色/权限管理 |
| `/gasExplorer` | `gas_explorer_page()` | 气体数据库管理页（查询/增删/导出 Excel） |
| `/chemicalExplorer` | `chemical_explorer_page()` | 化学品数据库管理页 |
| `/accidents` | `accidents_page()` | 事故教育页（案例列表 + 统计图表联动） |
| `/caseBrowser` | `case_browser_page()` | 案例文件浏览页（树状目录 + PDF 预览） |
| `/sensors` | `sensors_page()` | 传感器监控页（实时数据/历史曲线/增删传感器） |

### 3.2 仿真任务界面

| 路由 | 处理函数 | 功能 |
|------|----------|------|
| `/simulationFDS` | `simulation_page_fds()` | CFD 模型（二维平面）仿真任务界面 |
| `/simulationFDS3D` | `simulation_page_fds3d()` | CFD 三维模型仿真任务界面（内嵌输入卡编辑器） |
| `/simulationHysplit` | `simulation_page_hysplit()` | 拉格朗日模型仿真任务界面 |
| `/simulationGaussian` | `simulation_page_gaussian()` | 高斯模型仿真任务界面 |
| `/simulationBackward` | `simulation_page_backward()` | 追溯模型仿真任务界面 |

各仿真界面的「提交任务」按钮受 `computation` 权限控制：无该权限的用户不显示按钮，提交回调内亦做服务端校验（见 5.1 节 `current_user_can`）。

### 3.3 结果查看页（FastAPI 静态页 + 参数注入）

| 路由 | 处理函数 | 参数 | 功能 |
|------|----------|------|------|
| `/room` | `show_room()` | `session` | CFD 二维结果查看页（平面图 + 时间轴 + 危险区等值线） |
| `/room3d` | `show_room3d()` | `session` | CFD 三维结果查看页（体渲染 + 障碍物场景 + 检测点波形） |
| `/map` | `show_map()` | `lat, lon, zoom, session, city` | 拉格朗日模型结果地图页 |
| `/map_gaussian` | `show_map_gaussian()` | 同上 | 高斯模型结果地图页 |
| `/map_backtrack` | `show_map_backtrack()` | 同上 | 追溯模型结果地图页 |
| `/data/case/{case_name:path}` | `serve_pdf()` | 路径参数 `case_name` | 提供 PDF 案例文件下载/预览 |

参数均为 URL 查询串。`session` 为一次模拟的会话 ID（形如 `2026-11-25-16-00-00-<uuid>`）；未指定会话时页面进入「历史选择」模式，从下拉列表载入历史结果。

## 4 HTTP 数据接口 API

以下接口均通过 HTTP GET 调用，返回 JSON 或二进制数据，供结果查看页按帧刷新使用。

### 4.1 CFD 模型（二维平面）

| 接口 | 参数 | 返回 |
|------|------|------|
| `/get_fds_simulation_result/{session}` | 路径参数 `session` | 一次模拟的完整状态 JSON：`status`、`frames`、`environment`、`config`、`devc` 检测点读数 |
| `/get_fds_simulation_frame?session=…&frame=…` | `session`、`frame`（帧文件名） | 该帧 PNG 图像（浓度值图，像素灰度线性对应浓度） |
| `/get_fds_simulation_template?session=…` | `session` | 该次模拟实际使用的输入卡原文 |

### 4.2 CFD 三维模型

| 接口 | 参数 | 返回 |
|------|------|------|
| `/get_fds3d_simulation_result/{session}` | `session` | 完整状态 JSON：`status`、`frames`、`volume` 体网格信息、`environment`（含障碍物染色）、`config` |
| `/get_fds3d_simulation_frame?session=…&frame=…` | `session`、`frame` | 该帧体数据（uint8 二进制，x 方向最快，供三维纹理采样） |
| `/get_fds3d_simulation_template?session=…` | `session` | 该次模拟实际使用的三维输入卡原文 |

### 4.3 拉格朗日模型 / 高斯模型 / 追溯模型

三个模型接口结构一致，仅前缀不同（`hysplit` / `hysplit_gaussian` / `hysplit_backward`），以拉格朗日为例：

| 接口 | 参数 | 返回 |
|------|------|------|
| `/get_hysplit_simulation_result/{session}` | `session` | 完整状态 JSON：`status`、`frames`、`environment`（城市/计算域/监测点）、`config` |
| `/get_hysplit_simulation_frame?session=…&frame=…` | `session`、`frame` | 该帧浓度分布 PNG |
| `/get_hysplit_simulation_table_json?session=…` | `session` | 监测数据表 `table.json`（列优先 JSON，供时序图） |
| `/get_hysplit_simulation_template?session=…` | `session` | 该次模拟实际使用的控制文件原文 |

高斯模型对应 `/get_hysplit_gaussian_simulation_*`，追溯模型对应 `/get_hysplit_backward_simulation_*`，参数与返回结构相同。

### 4.4 监测点与传感器

| 接口 | 参数 | 返回 |
|------|------|------|
| `/get_city_stations` | `city`（城市名）、`year, month, day, start_hour, duration_hours`（监测时段） | 该城市的监测点列表与模拟监测数据（城市概览、站点经纬度、读数） |
| `/latest_sensor_data` | 无 | 全部传感器的最新读数 JSON |

## 5 后端模块 API 明细

以下按模块列出公开函数与类。签名与功能说明摘自源代码，内部辅助函数（下划线开头）未逐一列出，可按源文件查看。

### 5.1 应用入口 `python/main.py`

**鉴权辅助与中间件**

| 名称 | 功能 |
|------|------|
| `current_user_can(perm_name)` | 判断当前登录用户是否拥有某项权限（权限-角色映射见 `conf/permission.yml`），未登录返回 False |
| `EnhancedAuthMiddleware` | 鉴权中间件类，对敏感路由做登录态检查，未登录重定向至登录页 |

**数据管理界面类**

| 类 | 主要方法 | 功能 |
|------|----------|------|
| `GasManagementUI` | `refresh_data / on_search / on_add_gas / on_delete_gas / update_table / update_stats / on_export_excel / on_sort / create_ui` | 气体库管理界面：搜索、添加、删除、排序、导出 Excel |
| `ChemicalManagementUI` | 同上（对应化学品字段） | 化学品库管理界面 |

**结果组装辅助**

| 函数 | 功能 |
|------|------|
| `fmt_number(value, digits)` | 历史下拉标签用的短数字格式，取不到返回 None |
| `value_range_suffix(entry)` | 历史下拉标签追加「量程 a ~ b」 |
| `opt_number(value)` | 数字输入框值转 float 或 None（留空表示查看端按量程自动取） |
| `mk_city_station_panel(default_city)` | 创建「城市选择 / 监测点表格 / 监测数据时序图」控件组，三个扩散模型界面共用 |

### 5.2 CFD 模型（二维平面）`python/fds/`

**`parse_fds.py` — 输入卡解析**

| 函数 | 功能 |
|------|------|
| `iter_namelists(text)` | 迭代文本中每个 `&NAME ... /` 输入块，返回 (名称, 块体) |
| `parse_namelist(body)` | 将块体解析为 `{键: [值列表]}` 字典 |
| `parse_fds_environment(text)` | 将输入文件解析为 UI 使用的环境描述（网格、几何、时间、检测点） |
| `parse_fds_file(path)` | 从文件路径读取并解析输入卡 |
| `read_devc_series(path)` | 读取检测点 CSV，返回 `{names, units, times, values}` |

**`simulate.py` — 模拟调度**

| 函数 | 功能 |
|------|------|
| `guess_spec_id(gas_name)` | 按气体库中文名猜测输入卡组分名，猜不到返回空串 |
| `mk_fds_session()` | 生成 `YYYY-MM-DD-HH-MM-SS-<uuid>` 形式的会话 ID |
| `assert_within_domain(blocks, bounds, where)` | 校验几何体在计算域内，越界抛异常（防止求解器静默丢弃） |
| `merge_config(config)` | 用户配置与默认值合并，None 表示用默认值 |
| `render_fds(template_text, cfg, sensors, session)` | 将模板输入卡的占位符填成一次具体模拟的输入文件 |
| `simulate_with_fds(sensors, config)` | 渲染输入文件并启动求解计算，返回 session |
| `simulation_status(session_dir)` | 读取会话状态标记，返回 success / failed / pending |
| `simulation_dir(session)` | 会话名转目录路径，校验防路径穿越 |
| `list_fds_simulations()` | 按时间倒序列出全部模拟目录及其状态 |
| `get_fds_simulation_result_history()` | 已成功会话的 ID 列表（历史下拉用） |
| `get_fds_simulation_template(session)` | 取回该次模拟实际用的输入卡原文 |
| `get_fds_simulation_result(session)` | 一次模拟的完整状态：状态、产物、帧、环境、配置、检测点读数 |

### 5.3 CFD 三维模型 `python/fds3d/`

文件 `python/fds3d/simulate.py`：

| 函数 | 功能 |
|------|------|
| `mk_fds3d_session()` | 生成会话 ID（与二维模型一致） |
| `merge_config(config)` | 用户配置与默认值合并 |
| `get_fds3d_default_template()` | 编辑器预填用的默认输入卡文本 |
| `validate_fds_text(fds_text)` | 校验用户输入的三维输入卡文本，不合法抛 ValueError |
| `simulate_fds_text(fds_text, config)` | 直接运行用户写好的完整输入文件，返回 session |
| `parse_obst_list(fds_text)` | 从输入卡文本解析障碍物（OBST）列表，供页面表格显示 |
| `replace_obst_namelists(fds_text, obsts)` | 将文本中全部障碍物块替换为表格生成的版本（表格-文本双向联动） |
| `simulation_status(session_dir)` | 读取会话状态标记，返回 success / failed / pending |
| `simulation_dir(session)` | 会话名转目录路径，校验防路径穿越 |
| `volume_path(session, name)` | 体数据文件路径，仅允许 `volume/` 下的 `.bin` 文件 |
| `load_obst_colors()` | 读 `conf/fds3d_obst_color.yml`，返回 {障碍物名: 颜色} |
| `apply_obst_colors(env)` | 按配置给环境中的障碍物挂颜色字段 |
| `display_meta(meta)` | 将帧元信息换算成「显示单位」下的一组数 |
| `list_fds3d_simulations()` | 按时间倒序列出全部三维模拟目录及其状态 |
| `get_fds3d_simulation_result_history()` | 已成功会话的 ID 列表 |
| `get_fds3d_simulation_template(session)` | 取回该次模拟实际用的三维输入卡原文 |
| `get_fds3d_simulation_result(session)` | 一次三维模拟的完整状态：状态、帧、体网格、环境、配置、检测点读数 |

### 5.4 城市监测点 `python/hysplit/stations.py`

模块职责：城市监测点预设与模拟监测数据生成（当前支持北京、上海、南京、武威、张掖）。

| 函数 | 功能 |
|------|------|
| `city_names()` | 全部可用城市名列表 |
| `resolve_city(city)` | 将脏输入收敛成合法城市名，无效时退回默认城市 |
| `city_stations(city)` | 城市监测点列表（真实经纬度、站点类型：厂区/厂界/敏感点） |
| `city_center(city)` | 城市地图中心经纬度 |
| `city_bbox(city, half_deg)` | 城市计算域（经纬度框），地图与结果页共用 |
| `city_info(city)` | 城市概览（供页面与 `/get_city_stations` 接口） |
| `generate_monitoring(city, config, refresh)` | 生成（或从缓存读出）一个城市某时段的监测数据 |
| `monitoring(city, config, refresh)` | 页面入口：读缓存/重算，并补齐展示字段 |
| `stations_for_simulation(city, config, refresh)` | 给扩散模型用的释放点输入（真实经纬度 + 按峰值读数折算的释放强度） |
| `offset_to_lonlat(lat0, lon0, dx_km, dy_km)` | 以某点为原点按公里偏移换算经纬度 |

### 5.5 拉格朗日模型 `python/hysplit/`

**`mk_control.py` — 控制文件生成**

| 函数 | 功能 |
|------|------|
| `weather_data_folder()` | 读 `conf/simulation.yml` 配置的气象数据目录 |
| `met_file_name(year, month, day)` | 按命名规则推出该日期所属的气象文件名 |
| `mk_emitimes(points, year, month, day, hour, …)` | 生成释放清单文件（各释放点质量与时段） |
| `mk_control(points, year, month, day, …)` | 生成控制文件（释放点、气象、计算时段、输出设置） |
| `generate_meteorology_files_for_period(start_datetime, duration_hours, base_dir)` | 按模拟时段自动生成所需气象文件列表 |

**`mk_images.py` — 结果后处理**

| 函数 | 功能 |
|------|------|
| `frame_datetime(year, day_of_year, hour)` | 将「年内第几天 + 小时」换算为帧时刻 |
| `collect_and_generate_images(folder, year)` | 将浓度文本结果整理成帧图，写出 `frames.json` / `table.json`，返回帧数 |

**`simulate.py` — 模拟调度**

| 函数 | 功能 |
|------|------|
| `mk_hysplit_session()` | 生成会话 ID |
| `merge_config(config)` | 界面配置与默认值合并，None 不覆盖默认值 |
| `resolve_met_file(year, month, day)` | 找出该日期需要的气象数据文件 |
| `build_points(stations, config)` | 监测点转释放点（经纬度 + 质量） |
| `build_station_marks(stations)` | 地图站点标记（原始经纬度 + 读数） |
| `prepare_files(dst, points, config, met_dir, met_name)` | 将一次模拟所需输入文件写入会话目录 |
| `simulate_with_hysplit(stations, session, config)` | 启动一次模拟（后台进程），立即返回 session |
| `simulation_status(dst)` | 读标记文件判断状态，返回 (status, note) |
| `list_hysplit_simulations()` | 所有会话概览，新的在前 |
| `get_hysplit_simulation_result_history()` | 历史会话 ID 列表（兼容旧调用） |
| `get_hysplit_simulation_template(session)` | 取回该次模拟实际用的控制文件原文 |
| `build_environment(dst, config, stations)` | 前端画图所需环境信息：城市、经纬度框、监测点、气象来源 |
| `get_hysplit_simulation_result(session)` | 一次模拟的完整状态（结构与 CFD 模型 result 对齐） |
| `read_stations(dst)` | 读会话目录中的监测点（新会话 stations.json，旧会话兼容 sensors.json） |

### 5.6 高斯模型 `python/hysplit_gaussian/`

文件 `python/hysplit_gaussian/simulate.py`，与拉格朗日模型同构，仅模型设置不同：

| 函数 | 功能 |
|------|------|
| `mk_hysplit_gaussian_session()` | 生成会话 ID |
| `merge_config(config)` | 配置合并 |
| `prepare_files(dst, points, config, met_dir, met_name)` | 写入输入文件 |
| `simulate_with_hysplit_gaussian(stations, session, config)` | 启动一次高斯模型模拟（后台进程） |
| `list_hysplit_gaussian_simulations()` | 所有会话概览 |
| `get_hysplit_gaussian_simulation_template(session)` | 取回控制文件原文 |
| `build_environment(dst, config, stations)` | 环境信息组装 |
| `get_hysplit_gaussian_simulation_result(session)` | 一次模拟的完整状态 |

### 5.7 追溯模型 `python/hysplit_backward/`

文件 `python/hysplit_backward/simulate.py`，计算方向为向后积分（负时长），帧时刻为真实过去时刻：

| 函数 | 功能 |
|------|------|
| `mk_hysplit_backward_session()` | 生成会话 ID |
| `merge_config(config)` | 配置合并 |
| `resolve_met_files_backward(year, month, day, start_hour, duration_hours)` | 推出后向时段覆盖的全部气象周文件 |
| `prepare_files(dst, points, config, met_files)` | 写入输入文件 |
| `simulate_with_hysplit_backward(stations, session, config)` | 启动一次追溯计算（后台进程） |
| `list_hysplit_backward_simulations()` | 所有追溯会话概览（带量程） |
| `get_hysplit_backward_simulation_template(session)` | 取回控制文件原文 |
| `build_environment(dst, config, stations)` | 环境信息（含追溯起点） |
| `get_hysplit_backward_simulation_result(session)` | 一次追溯的完整状态 |

### 5.8 用户与权限 `python/auth/`

| 文件 | 类/函数 | 功能 |
|------|---------|------|
| `models.py` | `RoleEnum` | 角色枚举（admin/user/guest） |
| | `Permission` | 权限模型（数据库表） |
| | `User` | 用户模型，含 `set_password / check_password / has_role / has_permission / is_admin / to_dict` |
| `database.py` | `DatabaseManager` | 数据库管理器：`create_tables / drop_tables / get_session / close_session / initialize_data` |
| `auth_manager.py` | `PermissionManager` | 权限管理器：`initialize_permissions`（按 `conf/permission.yml` 初始化）、`assign_role_permissions`（按角色分配默认权限）、`add_permission_to_user / remove_permission_from_user`、`check_permission`（检查用户权限）、`check_permission_pattern`（正则匹配权限） |
| `user_service.py` | `UserService` | 用户服务：`create_user / authenticate_user / update_user_role / get_user_by_id / get_user_by_username / list_users / activate_user / deactivate_user / reset_user_passwd / remove_user` |
| `decorators.py` | `AuthContext` | 认证上下文：`set_current_user / check_permission` |
| | `require_permission(name)` | 权限检查装饰器，无权限抛异常 |
| | `require_role(name)` | 角色检查装饰器 |
| | `PermissionChecker` | 函数式权限检查器：`check / require` |

**权限约定**：权限在 `conf/permission.yml` 中定义（权限名 + 描述 + 适用角色），用户创建时按角色写入默认权限。`computation`（开始科学模拟）仅授予 admin 与 user 角色，guest 不具备，因此仿真界面不向 guest 显示提交按钮。

### 5.9 数据库浏览 `python/explorer/`

| 类 | 主要方法 | 功能 |
|------|----------|------|
| `ToxicGasDatabase`（`toxic_gas.py`） | `import_from_excel / add_gas / delete_gas / update_gas / search_gases / get_all_gases / get_gas_by_cas / get_gases_by_toxicity / get_toxicity_classes / get_statistics / export_to_excel` | 有毒气体数据库：Excel 导入、增删改查、按毒性筛选、统计与导出 |
| `ChemicalDatabase`（`chemical.py`） | `import_from_excel / add_chemical / delete_chemical / update_chemical / search_chemicals / get_all_chemicals / get_chemical_by_molecular_formula / get_chemicals_by_hazard / get_hazard_classes / get_statistics / export_to_excel` | 化学品数据库：Excel 导入、增删改查、按危险性筛选、统计与导出 |

### 5.10 传感器数据 `python/sensors/`

| 文件 | 类/函数 | 功能 |
|------|---------|------|
| `db_creator.py` | `init_database()` | 初始化传感器数据库表结构 |
| `sensor_reader.py` | `SensorDataReader` | `get_recent_data`（最近时长数据）、`get_latest_data`（最新一条）、`get_sensor_info`（传感器清单）、`get_data_as_dataframe`（DataFrame 格式） |
| `sensor_writer.py` | `SensorDataWriter` | `register_sensor / delete_sensor / write_sensor_data / batch_write_data / close` |
| `ui.py` | `SensorsUI` | 传感器监控页面：`create_sensors_page / refresh_data / filter_sensors / change_page / show_history / show_add_sensor_dialog / show_edit_sensor_dialog / show_delete_dialog` 等 |

### 5.11 事故统计 `python/accidents_stats.py`

| 函数 | 功能 |
|------|------|
| `parse_casualties(text)` | 从「造成损失及危害」文本解析（死亡人数, 受伤人数） |
| `gas_category(name)` | 将各种「泄漏气体」写法归入主类别 |
| `casualty_points(df)` | 每起事故一条散点 [死亡人数, 受伤人数] |
| `gas_counts(df)` | 按主类别统计事故起数（从多到少） |
| `scatter_option(points)` | 死亡-受伤人数散点图配置 |
| `pie_option(counts)` | 泄漏气体构成饼图配置 |

### 5.12 界面组件与工具

| 文件 | 函数/类 | 功能 |
|------|---------|------|
| `components/layout.py` | `with_layout(func)`、`with_layout_full_width(func)` | 页面装饰器：注入公共 header/footer |
| | `_apply_theme()` | 全局主题样式注入 |
| | `create_header() / create_footer() / create_user_info_section()` | 公共页头（含用户状态）、页脚、用户信息区 |
| `components/footer.py` | `with_footer(func)` | 页脚装饰器 |
| `util/user_session_manager.py` | `UserSessionManager` | 登录会话管理：`add_session / remove_session / update_activity / get_active_users / get_user_by_id / cleanup_inactive_sessions` |

## 6 数据结构与目录约定

### 6.1 模拟会话目录

每次模拟对应一个自包含的会话目录，命名 `YYYY-MM-DD-HH-MM-SS-<uuid>`，按模型分别存放：

| 模型 | 目录 |
|------|------|
| CFD 二维 | `fds/simulation/<session>/` |
| CFD 三维 | `fds3d/simulation/<session>/` |
| 拉格朗日 | `hysplit/simulation/<session>/` |
| 高斯 | `hysplitGaussian/simulation/<session>/` |
| 追溯 | `hysplitBackward/simulation/<session>/` |

目录内固定包含：

| 文件/子目录 | 说明 |
|-------------|------|
| 输入卡 | CFD 二维 `template.fds`；三维 `template3d.fds`；扩散模型 `CONTROL`（+ 释放清单） |
| `config.json` | 本次模拟的全部界面参数存档（含城市、量程、危险区阈值） |
| `stations.json` | 监测点清单（扩散模型；旧会话为 sensors.json，读取时自动兼容） |
| `frames.json` | 帧清单（前端时间轴唯一数据源）：`frames[{index, file, label, datetime}]`、`n_frames`、`v_min`、`v_max` |
| `img/`（三维为 `volume/`） | 帧图 / 体数据文件 |
| `table.json` | 监测数据表（列优先 JSON） |
| `run.log` | 运行日志 |
| 标记文件 | `success` / `failed`，状态判定以此为准 |

### 6.2 result 接口返回结构

各模型 result 接口返回结构对齐，主要字段：

```
{
  "status":       "success" | "failed" | "pending",
  "frames":       [ {index, file, label, datetime, ...}, ... ],
  "n_frames":     帧总数,
  "v_min"/"v_max": 浓度量程（前端上色与危险区阈值兜底用）,
  "environment":  { 城市 city、中心 city_center、计算域 bbox、
                    监测点 stations（含经纬度与读数）、障碍物 obst（三维） },
  "config":       本次模拟参数存档,
  "devc":         检测点时序读数（CFD 模型）
}
```

### 6.3 权限判定流程

```
登录请求 → UserService.authenticate_user()
        → app.storage.user 写入 {username, id, authenticated}
        → 页面/回调调用 current_user_can('computation')
        → PermissionManager.check_permission(user, name)
        → 比对 user.permissions（创建用户时按 conf/permission.yml 的角色映射写入）
```

## 7 配置文件说明

| 文件 | 内容 |
|------|------|
| `conf/permission.yml` | 权限定义：权限名、描述、适用角色（admin/user/guest）。当前权限项：create_user、delete_user、view_content、create_content、edit_content、delete_content、computation |
| `conf/simulation.yml` | 仿真运行配置：气象数据目录 `weatherData` 等 |
| `conf/project.yml` | 项目展示信息：名称、联系方式、简介 |
| `conf/fds3d_obst_color.yml` | 三维场景障碍物染色配置：按障碍物名指定颜色（修改后刷新页面即生效） |

## 8 前端静态资源说明

| 文件 | 功能 |
|------|------|
| `static/html/room.html` | CFD 二维结果查看页：平面图、时间轴、危险区三级等值线（轻伤/重伤/致死）、检测点波形 |
| `static/html/room3d.html` | CFD 三维结果查看页：体渲染、障碍物三维场景、时间轴（5/10/30/60 秒档位） |
| `static/html/map.html` | 拉格朗日模型结果地图页：浓度烟羽、监测点标记、三级危险区等值线 |
| `static/html/map_gaussian.html` | 高斯模型结果地图页 |
| `static/html/map_backtrack.html` | 追溯模型结果地图页 |
| `static/src/contour.js` | 共用等值线计算模块（挂载于 `window.Contour`）：`rings / segments / smoothRing / gridFromPoints / blurMasked / fillHoles / extent`，散点网格化 + 边界追踪 + 平滑，纯计算无 DOM |
| `static/src/mapbox-gl.js` | 本地化的地图渲染库 |
| `static/src/turf.min.js` | 本地化的地理计算库 |

## 9 初始化脚本

| 脚本 | 功能 |
|------|------|
| `python/init_auth_db.py` | 创建权限数据库、初始化角色与默认用户 |
| `python/init_gas_db.py` | 从 `data/gas/气体库.xlsx` 导入气体库 |
| `python/init_chemical_db.py` | 从 `data/chemical/` 导入化学品库 |
| `python/init_sensors_db.py` | 创建传感器数据库并写入示例数据 |
