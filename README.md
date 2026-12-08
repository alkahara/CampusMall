# CampusMall 校园好物

> 开发进度（2026-12-08）：阶段一至四已由用户手动验收。阶段五 UI 细节与刷新体验改进已实现并通过编译，待用户普通手动回归。详见[阶段四说明](docs/阶段四-模拟支付与订单手动验收.md)和[阶段五手动回归](docs/阶段五-UI细节与手动回归.md)。下文交付内容为原浏览版历史记录。

ArkTS / ArkUI 原生校园商品浏览应用，面向 HarmonyOS NEXT API 24。

支持五分类、64 件离线演示商品、LazyForEach、下拉刷新、有限分页、到底提示、关键词搜索和商品详情。

<p>
  <img src="交付/运行截图/final-home.jpeg" width="230" alt="校园好物首页" />
  <img src="交付/运行截图/detail.jpeg" width="230" alt="商品详情" />
  <img src="交付/运行截图/search-results.jpeg" width="230" alt="搜索结果" />
</p>

已在 API 24 Pura 90 模拟器编译运行，8 组逻辑测试、12 项设备验收通过。商品与价格为本地演示数据，不提供真实交易。

- [应用源码](CampusMall/)
- [独立交接说明](交付/README-交接.md)
- [分析、设计、代码说明及测试记录](交付/文档/)
- [模拟器 HAP](交付/应用/CampusMall-api24-unsigned.hap)

---

交接日期：2026-12-04。本包包含当前应用完整源码、全部项目辅助脚本、离线资源、已构建 HAP、说明文档和验收证据。

## 1. 接手时先了解这些

- 本项目对应《移动应用开发》课程大作业的**商城题**，采用 ArkTS、ArkUI、Stage 模型、Phone、API 24。
- **源码主副本是本包中的 `CampusMall/`。** `D:\HarmonyProjects\CampusMall` 是本机英文路径构建副本。一键脚本会用主副本覆盖同名构建文件；请只在主副本中改代码。
- 已完成五分类、64 件商品、原生懒加载列表、分页、下拉刷新、到底提示、搜索、空结果、商品详情与两种返回方式。
- 商品、规格、价格均为本地演示数据，无账号、服务端、购物车、下单或支付。运行时不依赖网络。
- 当前提供的是**无签名 API 24 模拟器 HAP**；真机需要配置接手者自己的开发签名。
- 已完成本机编译、8 组逻辑测试、12 项设备验收；未验证所有手机、其他 API 等级、横屏及性能基准。没有向教学平台提交。

## 2. 包内目录

```text
README.md                         本交接说明
CampusMall/                       应用源码主副本
  entry/src/main/ets/
    entryability/EntryAbility.ets 应用入口、页面装载、浅色模式
    pages/Index.ets               导航、搜索、Tabs、详情及系统返回
    model/Product.ets             商品类型、分页类型、金额格式
    data/Catalog.ets              五分类及64件商品，运行时数据
    data/ProductRepository.ets    分类、搜索、换序和分页读取
    viewmodel/CatalogController.ets 查询状态、防重入和过期请求处理
    viewmodel/ProductDataSource.ets IDataSource与列表变更通知
    view/GoodsList.ets            Refresh、List、LazyForEach与状态反馈
    view/ProductCard.ets          商品卡片
    view/ProductDetail.ets        商品详情与返回
  entry/src/main/resources/       页面资源、16张本地款式图片和SVG图标
  tests/catalog.test.cjs          逻辑回归测试
  catalog-data.json               数据核查副本；应用不直接读取它
  ASSET_SOURCES.json             图片来源、用途和SHA-256
  PRODUCT.md / DESIGN.md         产品范围和界面规范
tools/                            全部项目辅助脚本
docs/                             环境、原计划、调研及技能评估记录
research/coursework/              原始构建与验收证据
交付/
  文档/                           分析、设计、代码说明、测试记录，PDF及文本源
  应用/                           CampusMall-api24-unsigned.hap
  运行截图/                       实际应用截图
  验收清单.json                   已测项目与HAP哈希
MANIFEST.sha256.json              本交接包文件校验清单
```

未打入 IDE、SDK、模拟器镜像、安装包、原始课程课件、旧 GitHub 参考工程、依赖目录、构建缓存、个人 SDK 配置或签名密钥。`tools/` 中保留了调研和初始环境脚本，普通开发只需运行后文指出的脚本。

## 3. 开发环境与路径

已验证版本为 DevEco Studio **6.1.1.460**、HarmonyOS SDK **6.1.1.125 Release / API 24**、Node **18.20.1**、OHPM **6.1.2.285**、Hvigor **6.24.7**、JBR **21.0.8**。优先使用 IDE 自带工具链。

本机默认路径：

```text
IDE             D:\DevTools\DevEcoStudio\DevEco Studio
构建副本        D:\HarmonyProjects\CampusMall
Hvigor缓存      D:\HarmonyProjects\.hvigor-cache
临时目录        D:\DevTools\DevEcoInstallTemp
模拟器实例      D:\HarmonyProjects\Emulator
系统镜像        D:\HarmonyProjects\SystemImages
IDE缓存         D:\DevTools\DevEcoData
```

**Hvigor 实测不支持中文工程路径。** 可以将本包解压到英文目录，例如 `D:\Coursework\CampusMallHandoff`；脚本仍会将 `CampusMall/` 同步到单独的英文构建目录再编译。

换电脑时检查：

1. 在 `tools/Enter-DevEcoEnvironment.ps1` 调整默认 `DevEcoRoot`，并按实际磁盘调整缓存与 TEMP/TMP 路径。它们只影响当前 PowerShell 进程。
2. 在构建命令中用 `-BuildRoot` 指定英文构建目录；打开 IDE 时用 `Open-CampusMall.ps1 -ProjectPath` 指向同一目录。
3. `Start-CampusMallEmulator.ps1` 默认启动本机已存在的 `CampusMall_Pura90`，**不会创建或下载模拟器**。新电脑先在 DevEco 设备管理器创建 API 24 Phone 模拟器，再调整脚本内的实例名称、实例路径及镜像路径。
4. 构建安装脚本和设备验收脚本默认连接 `127.0.0.1:5555`，换设备后以 `hdc list targets` 结果为准并调整。

本机最初使用 4 GB 模拟器完成正式验收；最近因主机可用内存不足，改为 **2 GB 内存**并使用保留数据的冷启动，随后已成功打开商城。冷启动可能需要较长时间；启动前留出内存与磁盘空间。不要用“重置数据”代替冷启动。

## 4. 运行方法

下列命令均从**解压后的包根目录**执行，即同时包含 `README.md`、`CampusMall/`、`tools/` 的目录。建议使用 PowerShell 7。

### 只看当前成品：安装已打包的 HAP

先在 DevEco 中启动 API 24 模拟器，进入桌面并解锁；然后执行：

```powershell
. .\tools\Enter-DevEcoEnvironment.ps1
hdc list targets
# 根据上一条输出调整目标设备标识
hdc -t '127.0.0.1:5555' install -r '.\交付\应用\CampusMall-api24-unsigned.hap'
hdc -t '127.0.0.1:5555' shell aa start -a EntryAbility -b com.example.campusmall
```

包名为 `com.example.campusmall`，Ability 为 `EntryAbility`，模块为 `entry`，首页为 `pages/Index`。

### 修改源码后：编译并运行

```powershell
# 只编译；自动同步到英文路径并生成HAP
.\tools\Build-CampusMall.ps1

# 已启动并解锁模拟器时，编译、安装并打开
.\tools\Build-CampusMall.ps1 -Install

# 自定义英文构建目录
.\tools\Build-CampusMall.ps1 -BuildRoot 'D:\HarmonyProjects\CampusMall'

# 打开英文路径构建副本
.\tools\Open-CampusMall.ps1 -ProjectPath 'D:\HarmonyProjects\CampusMall'
```

成功编译后，HAP 更新到 `交付/应用/CampusMall-api24-unsigned.hap`；日志位于 `research/coursework/`。`local.properties` 由脚本按本机 SDK 路径生成，不需从其他人电脑复制。若更换构建目录，请同步调整 IDE 的工程位置。

## 5. 核心逻辑与修改入口

- **分类与商品**：修改 `Catalog.ets`。商品 ID 必须唯一且稳定，`categoryId` 必须对应分类，`image` 必须对应 rawfile 中实际存在的文件。金额 `priceCents` 使用整数分，显示时保留两位小数。
- **数据生成**：`tools/prepare_catalog.py` 是 64 件初始数据和图标的生成脚本。运行会重新生成 `Catalog.ets` 与 `catalog-data.json`，还会统一应用名称与浅色模式设置。若手动改过商品，先同步修改生成脚本，避免被覆盖。仅修改 `catalog-data.json` 不会改变应用内容。
- **分页**：每批 6 件，数据接口有 320ms 的本地演示延迟；具体在 `ProductRepository.ets`。LazyForEach 管理列表组件按需构建，分页管理分批读取，两者不是同一件事。
- **刷新**：轮次加一，推荐顺序移动 3 个位置，清空旧批次并读取首批。不是从互联网拉取商品；轮次变化与商品次序用于显示刷新结果。
- **并发控制**：`CatalogController` 的 `loading` 防重复加载，`generation` 使旧搜索、旧分页、旧刷新结果失效；异常可重试，组件销毁后不再回写。
- **列表数据源**：`ProductDataSource` 追加时通知 `onDataAdd`，重置时通知 `onDataReloaded`，LazyForEach 用商品 ID 作为键。
- **搜索和详情**：`Index.ets` 对输入做 250ms 防抖；搜索限于当前分类。详情覆盖在保留的列表上方，按钮与系统返回均关闭详情，保留列表状态。
- **界面与资源**：页面和组件在 `pages/`、`view/`，颜色与尺寸说明在 `DESIGN.md`。图片已随包保存，通常无需重新下载。

## 6. 测试与验收

```powershell
. .\tools\Enter-DevEcoEnvironment.ps1
# IDE安装路径不同时，显式指定其自带TypeScript的位置
$env:CAMPUSMALL_TYPESCRIPT = Join-Path (Split-Path $env:NODE_HOME -Parent) 'ohpm\node_modules\typescript'
node --test .\CampusMall\tests\catalog.test.cjs
```

8 组测试执行同一份纯逻辑 `.ets` 源码，覆盖数据唯一性、本地图片、全部分类的分页终点、搜索、刷新、防重复、竞态、错误重试、销毁和数据源通知。它通过 TypeScript 转译运行，**不能代替实际 ArkTS 编译和 UI 验收**。

正式设备验收为 12 项通过，证据保存在 `research/coursework/device-*.json`、`unit-tests.tap`、构建/安装/启动日志及 `交付/运行截图/`。本包同时附带既有 PDF 测试记录，测试日期及未测范围以其内容为准。

如需重做设备验收，安装 HAP 并进入模拟器桌面后使用 `python tools/verify_coursework_device.py <阶段>`。阶段依次为 `categories`、`pagination`、`refresh`、`search`、`reset`；不要并行运行，它们操作同一设备。首次启用系统键盘可能出现向导，应先由使用者完成初始化；脚本不自动同意隐私协议。`pagination` 依赖先前分类检查后的列表位置，需要整套运行时按上述顺序执行。

## 7. 辅助脚本与证据的边界

`tools/` 全部保留，便于继续维护，但不必全部执行：

- `Build-CampusMall.ps1`、`Enter-DevEcoEnvironment.ps1`、`Open-CampusMall.ps1`、`Start-CampusMallEmulator.ps1`：日常构建、工具链和启动。
- `verify_coursework_device.py`：原生设备验收。`Test-DevEcoEnvironment.ps1` 仅检查文件存在，不代表应用已经运行。
- `prepare_catalog.py`、`fetch_product_images.py`：初始数据/图标生成和固定图片下载；图片已打包，不需每次运行。
- `create_coursework_reports.py`、`render_coursework_reports.py`：文档生成与渲染。需 Python、ReportLab、Pillow、pypdf 和 Poppler；渲染脚本内的本机 Poppler 路径需按电脑调整。普通开发与运行不依赖这些工具。
- `research_github.py`、`fetch_research_details.py`：前期 GitHub 调研，会访问网络；不属于应用运行流程。
- `create_minimal_project.py`、`record_environment_verification.py`：最初 Hello World 环境验证脚本，包含历史路径和记录，不要对当前业务工程重新运行。
- `package_coursework.py`：原有课程材料包；`package_handoff.py`：本次代码交接包，保留完整根目录布局。

`research/environment-verification.json` 与 `research/logs/` 是最初 Hello World 的历史环境证据；当前商城应看 `research/coursework/`。本包保留正式业务证据，没有带入无关调试截图、输入法向导和完整第三方参考源码。

## 8. 接手后的优先事项

1. 在接手电脑按上面步骤成功编译、安装、运行，确认五分类、刷新、分页终点和搜索详情。
2. 按老师最终提交规则补齐真实成员姓名、学号、分工与文件命名。当前文档没有编造这些信息。
3. 核对是否需要另交录屏、PPT 或指定格式文档；当前包已有 PDF 和可编辑文本源，未制作演示视频或答辩 PPT。
4. 若改功能或数据，更新分析/设计/代码说明、运行截图和测试证据；重新构建后重新记录 HAP 哈希。历史验收清单不会因编译新 HAP 自动变成新版本结果。
5. 保持评分核心稳定，暂不扩大到真实支付和后台。若老师提出新要求，再明确增加范围。

## 9. 常见问题

- **Invalid project path**：检查构建目录是否有中文；从包根运行同步脚本，使用英文 `-BuildRoot`。
- **Device not found**：模拟器未就绪或设备标识不同，先运行 `hdc list targets`。
- **screen is locked**：先唤醒模拟器并上滑解锁，再启动 Ability；不需要为此关闭开发者模式。
- **模拟器启动慢或退出**：检查主机可用内存、虚拟内存与磁盘空间。此次运行曾由 4 GB 改成 2 GB 并冷启动成功；不要反复创建新镜像或清空已有用户数据。
- **源码改了却没生效**：确认改的是 `CampusMall/` 主副本，再运行构建脚本；不要只编辑构建副本。
- **商品改动丢失**：检查是否重跑了数据生成脚本。运行时只读 `Catalog.ets`。

## 10. 打包与来源

`MANIFEST.sha256.json` 为包内除清单自身以外文件的 SHA-256。重新打包在项目/包根执行 `python tools/package_handoff.py`，输出 `交付/CampusMall代码交接包.zip` 及旁边的 `.sha256` 文件。ZIP 不包含自身或其他旧 ZIP。

需求依据为课程作业 PDF 的商城部分。官方 OpenHarmony List Codelab 用于理解组件与职责，业务模块在新模板中重新实现；基础 Ability 与工程配置来自已安装 IDE 模板。固定图片来源记录在 `CampusMall/ASSET_SOURCES.json`。旧 GitHub 参考工程不属于当前应用源码；调研结论见 `docs/开源项目调研.md`。
