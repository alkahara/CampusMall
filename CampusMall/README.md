# 校园好物 CampusMall

ArkTS / ArkUI 原生商城课程项目。对应《移动应用开发》商城题，支持五分类、商品列表、上下滑动、下拉刷新、LazyForEach 懒渲染、有限分页、到底提示，并补充搜索、空结果、详情与返回。

## 快速运行

环境为 DevEco Studio 6.1.1.460、HarmonyOS SDK 6.1.1.125（API 24）。首次使用先安装同版 IDE、SDK 与 API 24 手机模拟器。

**Hvigor 不支持中文工程路径。** 本目录是源码主副本；`tools/Build-CampusMall.ps1` 将它同步到 `D:\HarmonyProjects\CampusMall` 后编译。修改本目录里的源码，再运行脚本；不要同时修改构建副本，以免下次同步覆盖改动。

从本目录的上一层课程目录执行：

```powershell
# 编译，生成交付/应用/CampusMall-api24-unsigned.hap
.\tools\Build-CampusMall.ps1

# 已启动模拟器时：编译、安装并打开应用
.\tools\Build-CampusMall.ps1 -Install

# 打开 DevEco 中的英文路径构建副本
.\tools\Open-CampusMall.ps1
```

在其他电脑可通过 `-BuildRoot 'D:\HarmonyProjects\CampusMall'` 修改构建目录。IDE 安装目录不同则先调整 `tools/Enter-DevEcoEnvironment.ps1` 的默认值。脚本只设置进程环境，不替换系统 Node 或 Java。

## 项目结构

`entry/src/main/ets/pages/Index.ets` 负责导航、搜索、Tabs 和详情显示；`view/` 是商品卡片、列表与详情；`model/Product.ets` 定义数据类型和金额格式；`data/Catalog.ets` 是 64 件商品、五分类；`ProductRepository.ets` 提供异步分页；`viewmodel/CatalogController.ets` 管理刷新、分页、防重入和过期请求；`ProductDataSource.ets` 实现原生 IDataSource。

`entry/src/main/resources/rawfile/products/` 是 16 张本地款式示意图，不同规格共用同款图片；`ASSET_SOURCES.json` 记录图片来源和哈希。`catalog-data.json` 是便于核查的数据副本，运行时使用 `Catalog.ets`。

## 数据与范围

64 件本地演示商品，每类 16 件，精选交错展示各类。每页 6 件，读取延迟 320ms 用于显示加载反馈。价格以整数分保存。刷新轮换推荐次序并重置为第一页；搜索按当前品类筛选名称、描述和标签。搜索与分类不共享请求，generation 标记使旧请求无法覆盖新选择。

没有账号、后台、购物车、下单或支付；详情明确提示演示数据。无签名 HAP 已用于本地 API 24 模拟器；真机需要使用自己的华为开发账号配置签名。

## 验证

从课程目录执行：

```powershell
. .\tools\Enter-DevEcoEnvironment.ps1
node --test .\CampusMall\tests\catalog.test.cjs
```

测试使用 DevEco 自带 TypeScript 转译器执行同一份纯逻辑 `.ets` 模块，验证 64 个唯一 ID、五分类分页终点、搜索、刷新、防重复、竞态、错误重试、销毁及数据源通知；不替代 ArkTS 编译和模拟器 UI 验收。

模拟器验收证据保存在上一级 `research/coursework/`。正式说明、HAP 和源码归档位于上一级 `交付/`。详细结果和未测范围以测试记录为准。

## 参考

作业 PDF 第 3–7 页是需求依据。官方 Codelab 的 List/LazyForEach 示例用于理解组件与职责拆分；商城业务代码在本次新工程中按要求重新编写，没有沿用旧版 Hvigor 配置。基础 Ability 来自已安装 IDE 模板。图片为 Unsplash 固定图片链接，出处见资源清单；不依赖运行时外链。
