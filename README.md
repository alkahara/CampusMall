# CampusMall 校园好物

HarmonyOS 原生校园商城课程项目，使用 ArkTS、ArkUI、Stage 模型，面向 Phone / API 24。商品、订单、支付和售后均为课程演示，不产生真实交易。

## 当前功能

- **逛逛**：五分类、64件本地商品、图片、懒加载、分页、下拉刷新和详情。精选横幅随商品滚动，其他分类直接展示商品。
- **全局搜索**：不受当前分类限制，支持常见别称与相关度排序；清空后恢复原分类。
- **账号与购物车**：注册、登录、退出、登录恢复；加购、合并数量、勾选、删除和金额计算。
- **地址与订单**：地址管理、结算、订单快照、模拟支付、取消待支付订单、状态筛选和订单详情。
- **收藏与最近浏览**：详情收藏与取消；按账号保存最近30件不同商品的浏览记录，支持清空。
- **我的**：账号卡片、订单状态快捷入口、收藏、浏览历史、地址及购物车入口。
- **AI助手**：DeepSeek V4.1 Flash（模型名 `deepseek-flash`），预算选购、商品卡片、订单及售后引导。通过本机Node.js后端调用模型，密钥不进入客户端。
- **模拟售后**：已支付订单可登记本地申请，状态为待处理；无商家审核或实际退款。

核心商城功能可离线运行，AI需要联网、后端服务和有效API密钥。本地账号与数据仅存在当前设备，不提供跨设备同步。对话发送前，助手页面说明会上传对话及订单号、状态、金额摘要，不上传收货地址。

## 环境

| 用途 | 版本 |
| --- | --- |
| IDE | DevEco Studio 6.1.1.460 |
| SDK | HarmonyOS 6.1.1.125 Release / API 24 |
| 模拟器 | Pura 90，HarmonyOS 6.1.1 / API 24 |
| 应用构建 | 优先使用IDE自带Node、OHPM、Hvigor与JBR |
| AI后端 | Node.js 24（与IDE构建环境分开）；无需安装npm依赖 |

## 打开、构建与安装

克隆到英文目录。例如仓库根目录 `D:\Projects\hw\CampusMall`，在DevEco中打开其下的 **`CampusMall/` 子目录**，同步依赖，选中模拟器后点击绿色运行按钮。

命令行仅编译，可在仓库根目录执行：

```powershell
. .\tools\Enter-DevEcoEnvironment.ps1
Push-Location .\CampusMall
try {
  hvigorw --mode module -p product=default -p module=entry@default assembleHap --no-daemon
} finally { Pop-Location }
```

输出：`CampusMall/entry/build/default/outputs/default/entry-default-unsigned.hap`。当前无发布签名；真机运行需配置自己的开发签名。

升级使用覆盖安装，避免卸载导致本地数据清空。数据库当前版本4，包含users、cart_items、addresses、orders、order_items、favorites、browse_history；登录状态、连接设置和模拟售后使用Preferences。

`tools/Build-CampusMall.ps1`、旧交接资料中存在同步到历史构建副本的流程。当前源码在英文目录可直接构建，不必使用默认覆盖 `D:\HarmonyProjects\CampusMall` 的旧脚本。

## 启动AI助手

AI后端是本机开发服务，不是已部署的公网服务。详细步骤：[AI配置与手动验收](docs/AI助手-配置与手动验收.md)。

1. 将 `assistant-server/.env.example` 复制为同目录 `.env`（已有时不要覆盖），填入自己的 `DEEPSEEK_API_KEY`。`.env` 被Git忽略，不能把密钥写入源码。
2. 在**独立的系统Node.js 24终端**启动后端，避免前面的IDE环境脚本切换Node版本：

```powershell
Set-Location D:\Projects\hw\CampusMall
.\assistant-server\Start-Assistant.ps1
```

3. 保持后端窗口运行，手动启动模拟器，在另一个终端建立设备到电脑的转发：

```powershell
& 'D:\DevTools\DevEcoStudio\DevEco Studio\sdk\default\openharmony\toolchains\hdc.exe' rport tcp:8787 tcp:8787
```

4. 应用进入“助手”，连接设置使用 `http://127.0.0.1:8787`。模拟器重启后可能要重建转发。

出现 `Failed to connect to the server` 时，先确认后端终端显示监听地址且未退出、转发命令成功；这个报错通常发生在请求抵达DeepSeek之前。后端缺少密钥、余额不足或上游失败会另行返回对应提示。

## 验证状态

| 范围 | 当前证据 |
| --- | --- |
| 阶段一至四：账号、购物车、地址、下单、模拟支付 | 用户反馈手动验收通过 |
| 首页及我的改版、收藏、最近浏览 | 编译通过，未记录完整手动验收通过 |
| AI助手与模拟售后 | 后端语法检查通过，应用编译通过；真实API与端到端流程待用户联调 |
| 自动化及安全测试 | 后续阶段按用户要求未执行，不能将编译成功视为功能验收 |

最近AI功能编译成功用时19.091秒。仍有SDK异常处理提示、弃用接口和未配置签名警告。未读取真实密钥、未主动发起收费模型调用。用户已遇到后端未监听及转发为空的连接问题，文档已补排查，不将其记为联调通过。

## 文档与代码入口

- [阶段一：账号](docs/阶段一-账号与主页面.md)、[阶段二：购物车](docs/阶段二-购物车与手动验收.md)
- [阶段三：地址与下单](docs/阶段三-地址与下单手动验收.md)、[阶段四：模拟支付与订单](docs/阶段四-模拟支付与订单手动验收.md)
- [阶段五：UI与回归](docs/阶段五-UI细节与手动回归.md)
- [收藏与最近浏览](docs/收藏与最近浏览-手动验收.md)、[AI配置与手动验收](docs/AI助手-配置与手动验收.md)
- [产品范围](CampusMall/PRODUCT.md)、[界面设计](CampusMall/DESIGN.md)

```text
CampusMall/entry/src/main/ets/
  pages/Index.ets             导航、账号、详情及功能入口
  data/                      商品、数据库、账号、购物车、地址、订单、收藏及历史
  model/                     商品和业务数据类型
  service/                   认证与AI请求
  view/                      商品、账号、交易、收藏历史和助手界面
  viewmodel/                 商品分页、刷新与懒加载数据源
assistant-server/            DeepSeek本机代理、空配置模板及启动脚本
  server.mjs                从CampusMall/catalog-data.json读取AI商品目录
  .env.example              无密钥模板；每位组员自行创建.env
  Start-Assistant.ps1        在单独终端启动服务
```

商品目录修改时，同步维护 `data/Catalog.ets` 与 `catalog-data.json`，避免客户端与AI后端目录不一致。

## 历史交付资料

`交付/`、`research/coursework/` 中的安装包、截图、PDF和验收证据来自最初浏览版，不代表本次新增功能的最新交付或测试结果。最新功能以当前源码及上述docs为准；未重新生成交付包或录制视频。

图片来源见 `CampusMall/ASSET_SOURCES.json`。上传协作时排除SDK、依赖、构建缓存、本机配置、API密钥与签名文件。
