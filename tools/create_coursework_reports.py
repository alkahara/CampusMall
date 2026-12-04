"""Generate requirements, design, code and evidence PDFs from the actual project."""
import hashlib, json, re, shutil, textwrap
from datetime import datetime
from pathlib import Path
from xml.sax.saxutils import escape

from reportlab.lib import colors
from reportlab.lib.enums import TA_CENTER
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle
from reportlab.lib.units import mm
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.pdfbase.cidfonts import UnicodeCIDFont
from reportlab.platypus import SimpleDocTemplate, Paragraph, Spacer, PageBreak, Table, TableStyle, Image, Flowable, Preformatted

ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'交付/文档'
OUT.mkdir(parents=True,exist_ok=True)
EVIDENCE=ROOT/'research/coursework'
screens=ROOT/'交付/运行截图'
screens.mkdir(parents=True,exist_ok=True)
for name in ['category-featured','category-phone','category-clothing','category-style','category-home','pagination-end','refresh-before','refresh-after','search-results','search-empty','detail','final-home']:
 p=EVIDENCE/f'{name}.jpeg'
 if p.exists(): shutil.copy2(p,screens/p.name)

font='CN'
try: pdfmetrics.registerFont(TTFont(font,r'C:\Windows\Fonts\simsun.ttc',subfontIndex=0))
except Exception:
 font='STSong-Light'; pdfmetrics.registerFont(UnicodeCIDFont(font))
W,H=A4
WIDTH=W-88
styles={
 'title':ParagraphStyle('title',fontName=font,fontSize=21,leading=29,textColor=colors.HexColor('#183D32'),spaceAfter=14),
 'h':ParagraphStyle('h',fontName=font,fontSize=14,leading=21,spaceBefore=14,spaceAfter=8,keepWithNext=True),
 'body':ParagraphStyle('body',fontName=font,fontSize=10.8,leading=18,spaceAfter=8,wordWrap='CJK'),
 'small':ParagraphStyle('small',fontName=font,fontSize=8.8,leading=13,spaceAfter=5,wordWrap='CJK'),
 'cell':ParagraphStyle('cell',fontName=font,fontSize=9.5,leading=15,wordWrap='CJK'),
 'caption':ParagraphStyle('caption',fontName=font,fontSize=9,leading=14,alignment=TA_CENTER,spaceBefore=6,spaceAfter=10),
 'code':ParagraphStyle('code',fontName='Courier',fontSize=8,leading=12,backColor=colors.HexColor('#F3F5F1'),borderPadding=8,spaceAfter=12),
}
def p(text,style='body'): return Paragraph(escape(text).replace('\n','<br/>'),styles[style])
def table(rows,widths):
 rows=[[p(str(value),'cell') for value in row] for row in rows]
 t=Table(rows,colWidths=widths,repeatRows=1,hAlign='LEFT')
 t.setStyle(TableStyle([
  ('BACKGROUND',(0,0),(-1,0),colors.HexColor('#EAF1E8')),
  ('VALIGN',(0,0),(-1,-1),'TOP'),('BOX',(0,0),(-1,-1),.5,colors.HexColor('#D9DFD7')),
  ('INNERGRID',(0,0),(-1,-1),.4,colors.HexColor('#D9DFD7')),
  ('TOPPADDING',(0,0),(-1,-1),7),('BOTTOMPADDING',(0,0),(-1,-1),7),
  ('LEFTPADDING',(0,0),(-1,-1),8),('RIGHTPADDING',(0,0),(-1,-1),8),
 ]))
 return t

class FlowDiagram(Flowable):
 def __init__(self,labels):
  super().__init__(); self.labels=labels; self.width=WIDTH; self.height=len(labels)*44-10
 def draw(self):
  c=self.canv
  for i,label in enumerate(self.labels):
   y=self.height-(i+1)*44+10
   c.setFillColor(colors.HexColor('#EEF3EA')); c.setStrokeColor(colors.HexColor('#BCD0BC'))
   c.roundRect(58,y,WIDTH-116,30,6,fill=1,stroke=1)
   c.setFont(font,10); c.setFillColor(colors.HexColor('#183D32'))
   c.drawCentredString(WIDTH/2,y+11,label)
   if i<len(self.labels)-1:
    c.line(WIDTH/2,y,WIDTH/2,y-11)
    c.line(WIDTH/2,y-11,WIDTH/2-3,y-7); c.line(WIDTH/2,y-11,WIDTH/2+3,y-7)

def image_row(names,captions,height=285):
 cells=[]
 for name,caption in zip(names,captions):
  source=EVIDENCE/f'{name}.jpeg'
  if not source.exists(): raise RuntimeError(f'Missing actual screenshot: {source}')
  im=Image(str(source),width=height*1320/2856,height=height)
  cells.append([im,p(caption,'caption')])
 return Table([cells],colWidths=[WIDTH/len(cells)]*len(cells),hAlign='CENTER')

def make(title,filename,pages):
 story=[]; source=['# '+title,'','版本：1.0；核验日期：2026-12-04。','']
 for index,blocks in enumerate(pages):
  if index: story.append(PageBreak())
  story.append(p(title if index==0 else title+'（续）','title'))
  if index==0: story.append(p('CampusMall 校园好物 / HarmonyOS NEXT / ArkTS / API 24','small'))
  for kind,content in blocks:
   if kind=='h': story.append(p(content,'h')); source.extend(['## '+content,''])
   elif kind=='p': story.append(p(content)); source.extend([content,''])
   elif kind=='small': story.append(p(content,'small')); source.extend([content,''])
   elif kind=='table':
    rows,widths=content; story.append(table(rows,widths)); story.append(Spacer(1,8))
    source.extend(['；'.join(map(str,row)) for row in rows]); source.append('')
   elif kind=='flow': story.append(FlowDiagram(content)); story.append(Spacer(1,12)); source.extend([' → '.join(content),''])
   elif kind=='images':
    names,captions,height=content; story.append(image_row(names,captions,height)); source.extend([f'![{caption}](../运行截图/{name}.jpeg)' for name,caption in zip(names,captions)])
   elif kind=='code': story.append(Preformatted(content,styles['code'])); source.extend(['```text',content,'```',''])
 def footer(c,doc):
  c.setStrokeColor(colors.HexColor('#D9DFD7')); c.line(44,39,W-44,39)
  c.setFont(font,8); c.setFillColor(colors.HexColor('#59665E'))
  c.drawString(44,26,'校园好物 CampusMall  |  课程项目文档  |  2026-12-04')
  c.drawRightString(W-44,26,str(doc.page))
 doc=SimpleDocTemplate(str(OUT/(filename+'.pdf')),pagesize=A4,rightMargin=44,leftMargin=44,topMargin=40,bottomMargin=52,title=title,author='CampusMall 项目小组')
 doc.build(story,onFirstPage=footer,onLaterPages=footer)
 (OUT/(filename+'.md')).write_text('\n'.join(source),encoding='utf-8')

analysis=[
 [
 ('h','1 项目背景与目的'),
 ('p','大学生在上课、社团活动、通勤和宿舍生活中，需要快速发现不同类别的日常用品。本项目以“校园好物”为场景，设计一款原生商品浏览应用，用统一的列表承载多类别信息，并通过刷新和按需加载维持清晰、连续的浏览体验。'),
 ('p','项目目标是完成课程商城题要求的需求分析、界面绘制、列表交互和更多品类，并形成可编译、可运行、可核查的交付材料。评价以《移动应用开发》课程大作业(1).pdf 第 3–7 页为准；附加搜索与详情用于连接浏览流程。'),
 ('h','2 评分要求与实现范围'),
 ('table',([
 ['评分项','分值','实现与对应材料'],
 ['设计分析','20','项目背景、目的、功能划分、流程图；本分析文档与设计文档。'],
 ['绘制商品列表','25','图片、标签、名称、描述、价格；原生 ProductCard 与 GoodsList。'],
 ['页面相关操作','35','纵向滑动、下拉刷新、分批加载、最终到底提示；原生 Refresh / List / LazyForEach。'],
 ['更多品类','20','精选、手机、服饰、穿搭、家居；五类均有真实列表内容。'],
 ],[87,38,WIDTH-125])),
 ('p','作业明确交付分析文档、设计文档、功能代码及代码说明。运行截图、自动测试与设备验收记录用于支持验收，不另行虚构评分项。'),
 ('h','3 项目边界'),
 ('p','商品、规格和价格采用本地演示数据，图片为款式示意图。应用不接入真实账号、后台、支付、下单或在线交易。无需网络即可完成核心演示；不把本地异步分页描述为真实服务器请求。')
 ],
 [
 ('h','4 功能划分'),
 ('table',([
 ['模块','用户行为与预期结果'],
 ['商品浏览','启动后读取精选第一页，展示商品图片、名称、价格与说明；上下滑动查看其他商品。'],
 ['多品类','点击或横向滑动原生 Tabs，进入对应商品集合；精选 64 件，其他四类各 16 件。'],
 ['刷新与分页','下拉更新推荐次序、重置为首批；接近列表底部追加下一批；最终提示已经到底。'],
 ['搜索筛选','输入名称、描述或标签关键词，按当前品类筛选；无匹配时展示恢复建议；清空后恢复完整分类。'],
 ['商品详情','点击商品查看大图、名称、价格、规格与演示说明；返回后保留列表和搜索状态。'],
 ['异常与边界','加载时防重复；新查询使旧请求失效；读取错误时允许重试；销毁后不再更新页面。'],
 ],[86,WIDTH-86])),
 ('h','5 主要业务流程'),
 ('flow',['启动应用 → 选择分类或搜索关键词','异步读取第一页 → 展示商品列表','向下浏览 → 按需构建可见商品项','到达列表尾部 → 读取下一页并追加','仍有下一页：继续浏览；无下一页：提示到底']),
 ('small','旁路：下拉刷新会使旧请求失效，轮换推荐次序后重新读取第一页；点击任意商品进入详情，再返回列表。')
 ],
 [
 ('h','6 可验收的需求'),
 ('table',([
 ['编号','验收标准','检查方式'],
 ['FR-01','冷启动显示精选商品，图片无外链依赖','安装运行与首屏截图'],
 ['FR-02','五类均有内容且不串类','设备逐类点击与数据断言'],
 ['FR-03','支持上下滑动和原生 LazyForEach','实际手势、布局与源码'],
 ['FR-04','刷新有加载反馈、换序和重置','手机刷新前后 ID 及计数'],
 ['FR-05','每页至多 6 件，终点有限且不重复','6→12→16、终点后再滑'],
 ['FR-06','搜索可筛选、显示空态、清空恢复','逻辑测试及设备输入'],
 ['FR-07','详情内容对应商品，返回可继续浏览','实际点击与返回'],
 ['FR-08','可复现编译，交付材料与源码一致','构建日志、归档与版本哈希'],
 ],[47,WIDTH-167,120])),
 ('h','7 非功能要求与取舍'),
 ('p','稳定性优先于扩展业务。所有图片随包保存；价格使用整数分，避免浮点运算引起显示误差。列表使用稳定商品 ID，避免刷新与分页时出现复用混乱；异步请求通过 generation 隔离，重复触底不发起并发追加。'),
 ('p','页面按可用宽度伸缩，使用原生安全区、滚动容器与文本省略。目标设备为 API 24 Pura 90 模拟器，已完成该设备实际验证；未将未测真机、横屏或全部设备适配描述为已通过。'),
 ('h','8 交付与小组展示'),
 ('p','交付包包含工程源码与本地资源、三类说明文档、运行指南、测试记录、截图及模拟器 HAP。四人答辩可按需求分析与集成、页面与资源、数据与交互、测试与材料划分讲解。真实成员姓名与学号应使用小组实际信息，文档不编造人员贡献或测试经历。')
 ]
]

design=[
 [
 ('h','1 技术与总体结构'),
 ('p','应用采用 ArkTS、ArkUI 声明式组件和 Stage 模型，使用 DevEco Studio 6.1.1.460、HarmonyOS SDK 6.1.1.125（API 24）构建。单 entry 模块，无第三方运行依赖、无网络权限。'),
 ('flow',['EntryAbility → Index（Navigation / Tabs / Search）','GoodsList / ProductCard / ProductDetail（视图）','CatalogController（查询状态与请求有效性）','ProductRepository（筛选、排序与分页）','Catalog（64 件商品） / rawfile（本地资源）']),
 ('h','2 模块职责与依赖'),
 ('table',([
 ['模块','职责'],['Index','导航标题、搜索防抖、分类页签、详情显示与系统返回。'],
 ['GoodsList','连接控制器和原生 Refresh / List；显示加载、空态、错误和到底状态。'],
 ['CatalogController','刷新、分页、重试、防重入、旧请求丢弃，向视图发布快照。'],
 ['ProductRepository','按分类与关键词筛选、按轮次换序、返回分页结果。'],
 ['ProductDataSource','实现 IDataSource；追加时发出 onDataAdd，重置时发出 onDataReloaded。'],
 ],[112,WIDTH-112])),
 ],
 [
 ('h','3 页面与浏览路径'),
 ('images',(['final-home','detail'],['首页：固定导航、搜索与分类，商品纵向滚动','详情：大图、价格、规格和返回'],300)),
 ('p','首页顶区展示品牌、搜索与校园生活推荐；Tabs 提供精选、手机、服饰、穿搭、家居。每个品类都使用相同 GoodsList 组件，持有独立控制器和滚动器，切换时不会共享分页结果。'),
 ('p','输入搜索词时隐藏推荐横幅，给结果留出空间。搜索有 250ms 防抖；提交搜索立即执行并收起键盘。详情覆盖在仍保留的列表之上，按钮返回和系统返回均关闭详情。'),
 ('h','4 原生组件的使用'),
 ('p','Navigation 承载标题；Tabs / TabContent 承载品类；List / ListItem / LazyForEach 承载商品；Refresh 实现下拉刷新；Scroll 承载详情长内容。API 24 使用原生 Refresh 处理手势，避免手写 onTouch 与列表滚动竞争。'),
 ('p','课程示例演示 Scroll 嵌套 List 的实现方式；本工程将商品列表作为唯一纵向主滚动区域，详情使用 Scroll。核心功能及所用原生组件保持一致，不制造无约束嵌套滚动。')
 ],
 [
 ('h','5 数据模型'),
 ('table',([
 ['字段','类型与作用'],['Product.id','string，稳定且唯一的商品标识，用作 LazyForEach 键。'],
 ['categoryId / name','品类标识与可搜索名称。'],['priceCents','number，整数分；仅展示时 /100 并保留两位小数。'],
 ['description / tag','描述与标签，参与搜索。'],['image / specification','本地 rawfile 相对路径；规格与演示说明。'],
 ['CatalogPage','items、total、hasMore，描述一次读取结果。'],['CatalogSnapshot','商品集、计数、loading、refreshing、hasMore、revision、error。'],
 ],[120,WIDTH-120])),
 ('p','每个普通品类有 4 个款式、每款 4 个规格，共 16 件；四类合计 64 件，精选交错排列四类。16 张款式图片随包保存，不同规格共用同款示意图，详情不将图片解释为精准实物信息。'),
 ('h','6 分页、刷新与竞态处理'),
 ('flow',['select / refresh：generation + 1，使旧结果失效','重置 items / total；标记 loading / refreshing','Repository 筛选 → 换序 → slice(offset, offset+6)','返回时核对 generation；不匹配直接丢弃','去重合并 → 发布快照 → 更新 IDataSource']),
 ('small','loadMore 在 loading=true 或 hasMore=false 时立即返回；刷新每轮移动 3 个位置，读取第一页并显示推荐轮次；dispose 也会递增 generation。')
 ],
 [
 ('h','7 列表状态设计'),
 ('table',([
 ['状态','界面反馈','退出条件'],['首次加载','进度指示与正在加载商品','第一页读取完成'],
 ['可继续浏览','已加载数 / 总数；原生列表','触底、搜索、刷新'],['下一页加载','进度指示，拒绝重复读取','追加完成或错误'],
 ['刷新','原生刷新指示，清空旧批次','新轮次第一页完成'],['空结果','没有找到商品及换词提示','修改或清空搜索'],
 ['已到底','已经到底了及商品总数','重新搜索或刷新'],['读取失败','具体错误文案与重新加载按钮','重试成功或改变查询'],
 ],[75,WIDTH-170,95])),
 ('h','8 视觉、资源与可访问性'),
 ('p','画布 #F7F8F5、主色 #245C48、主文字 #183D32、次文字 #59665E、价格 #B74728。正文 14–16fp，商品价格 21fp；卡片圆角 14vp，间距使用 4/8/12/16/24vp。标题层级、价格颜色和分类选中标记帮助快速扫视。'),
 ('p','商品图片 112×122vp，文字区域通过 layoutWeight 伸缩；长名称最多两行，描述一行省略，详情保留完整信息。卡片提供商品名称、金额和查看详情的辅助描述；返回按钮具有明确名称。采用应用内浅色模式以保持对比度一致。'),
 ('h','9 扩展与限制'),
 ('p','Repository 与 UI 分离，可替换为真实数据接口，但当前版本不声称具有联网交易能力。请求序号防止 UI 过期结果生效，不取消已经开始的底层异步读取。当前分页从内存目录筛选切片，不等同于服务端节省网络流量；LazyForEach 则减少列表组件的预先构建，两者分别解决不同问题。')
 ]
]

code=[
 [
 ('h','1 环境与工程位置'),
 ('p','源码主副本为课程目录下的 CampusMall。Hvigor 实测拒绝中文项目路径，因此一键脚本同步源码到英文路径 D:\\HarmonyProjects\\CampusMall 编译。修改源码主副本，再执行脚本；避免同时修改构建副本。'),
 ('table',([
 ['工具','本机验证版本'],['DevEco Studio','6.1.1.460'],['HarmonyOS SDK','6.1.1.125 Release / API 24'],
 ['Node / OHPM','18.20.1 / 6.1.2.285'],['Hvigor / JBR','6.24.7 / 21.0.8'],['模拟器','Pura 90 / 1320×2856 / API 24'],
 ],[135,WIDTH-135])),
 ('h','2 目录与文件说明'),
 ('code','CampusMall/\n  AppScope/                    application metadata\n  entry/src/main/ets/\n    entryability/EntryAbility.ets\n    pages/Index.ets\n    model/Product.ets\n    data/Catalog.ets\n    data/ProductRepository.ets\n    viewmodel/CatalogController.ets\n    viewmodel/ProductDataSource.ets\n    view/ProductCard.ets\n    view/GoodsList.ets\n    view/ProductDetail.ets\n  entry/src/main/resources/rawfile/\n    products/                  16 local JPEG images\n    icons/                     authored SVG icons\n  tests/catalog.test.cjs'),
 ('p','根目录 build-profile.json5 指定 API 24 与 Stage 工程，oh-package.json5 无第三方业务依赖；main_pages.json 指向 pages/Index。local.properties 为机器 SDK 路径，由脚本生成，不作为便携源码配置提交。')
 ],
 [
 ('h','3 关键代码与数据流'),
 ('p','Index 将输入分为 keyword（输入框即时值）和 query（实际查询值），用 250ms 防抖减少输入过程中的重复请求；分类由原生 Tabs 维护。点击卡片将 Product 交给 ProductDetail，系统返回优先关闭详情。'),
 ('p','GoodsList 在生命周期中创建 CatalogController，收到 CatalogSnapshot 后更新计数、刷新状态和 ProductDataSource。LazyForEach 使用 product.id 作为稳定键；List.cachedCount(2) 仅保留适量相邻缓存。触底调用 loadMore，下拉调用 refresh。'),
 ('h','4 分页与刷新算法'),
 ('code','query(category, keyword, offset, revision):\n  filtered = products.filter(category AND keyword)\n  shift = filtered.length ? revision * 3 % length : 0\n  ordered = filtered[shift:] + filtered[:shift]\n  items = ordered[offset : offset + 6]\n  hasMore = offset + items.length < filtered.length'),
 ('p','刷新 revision 加一，generation 加一并重置当前商品，再读取 offset=0；换序使刷新结果可见。分页 offset 始终取当前成功读取的商品数量，加载过程中拒绝重复请求；最后一页不足 6 件也正确结束。'),
 ('h','5 防重入与过期请求'),
 ('code','loadMore():\n  if loading OR !hasMore OR error: return\n  loading = true\n  await fetch(generation, items.length)\n\nfetch(request, offset):\n  page = await repository.query(...)\n  if request != generation: return\n  append unique IDs; update total and hasMore\n  loading = false; refreshing = false; emit()'),
 ('p','切换搜索、刷新或销毁会改变 generation，使旧请求无法写入新查询状态。异常时保留错误文案并允许 retry；重试从当前已加载长度继续。该机制不依赖异步调用完成先后顺序。')
 ],
 [
 ('h','6 编译、安装和测试'),
 ('p','在解压后的课程项目根目录使用 PowerShell。首次运行前需安装目标 IDE、API 24 SDK 和手机模拟器。Build-CampusMall 仅在本进程设置 Node、Java、SDK、HVIGOR_USER_HOME 与临时目录，不改全局 Node 或 Java。'),
 ('code','.\\tools\\Build-CampusMall.ps1\n\n# Existing local emulator must be connected:\n.\\tools\\Build-CampusMall.ps1 -Install\n\n# Logic regression tests:\n. .\\tools\\Enter-DevEcoEnvironment.ps1\nnode --test .\\CampusMall\\tests\\catalog.test.cjs'),
 ('p','默认构建目录 D:\\HarmonyProjects\\CampusMall 可用 -BuildRoot 指定其他英文目录。默认 IDE 路径在 Enter-DevEcoEnvironment.ps1 中定义。HAP 输出到交付/应用；编译日志保存到 research/coursework/build.txt。安装脚本默认连接 127.0.0.1:5555，其他设备需调整目标。'),
 ('h','7 自动测试与设备证据'),
 ('p','tests/catalog.test.cjs 用 DevEco 自带 TypeScript 转译器执行同一份纯逻辑 ArkTS 模块，验证数据完整性、全部分类分页、搜索、刷新、防重入、竞态、错误重试和 IDataSource 通知。UI 组件不通过 TypeScript 转译器验证，其兼容性由实际 ArkTS 编译和模拟器运行检查。'),
 ('p','设备脚本 tools/verify_coursework_device.py 通过 HDC/uitest 执行分类、滑动、刷新、搜索与返回，保存原始布局、截图和 JSON 记录。测试报告列出实际执行范围，不将源码检查等同于所有真机兼容验证。'),
 ('h','8 资源、来源与提交注意'),
 ('p','需求来自课程 PDF；官方 List Codelab 用于理解列表职责。本次商城业务模块重新实现；初始 Ability 与构建配置来自已安装 DevEco 模板。ASSET_SOURCES.json 记录固定图片来源与 SHA-256，SVG 图标为本项目绘制。'),
 ('p','源码归档不含 oh_modules、构建缓存、.idea、个人 SDK 路径或签名密钥。当前 HAP 为无签名模拟器版本；真实手机需自行配置开发签名。最终是否额外交视频、PPT 或特定命名格式，以教师另行通知为准，当前不声称已向教学平台提交。')
 ]
]

records=[]
for phase in ['categories','pagination','refresh','search','reset']:
 obj=json.loads((EVIDENCE/f'device-{phase}.json').read_text(encoding='utf-8'))
 assert all(t['passed'] for t in obj['tests']),f'{phase} has failing tests'
 records.extend(obj['tests'])
tap=(EVIDENCE/'unit-tests.tap').read_text(encoding='utf-8-sig')
assert '# pass 8' in tap and '# fail 0' in tap
assert 'BUILD SUCCESSFUL' in (EVIDENCE/'build.txt').read_text(encoding='utf-8-sig')
tests=[
 [
 ('h','1 验证范围与结论'),
 ('p',f'2026-12-04 在本机 API 24 Pura 90 模拟器执行验收。ArkTS 编译成功，应用安装、启动成功；8 组逻辑自动测试全部通过，设备脚本记录 {len(records)} 项通过。证据包含真实布局、截图、构建日志和测试结果。'),
 ('table',([
 ['项目','实际结果','证据'],['五分类','精选 64；其他四类各 16；未串类','device-categories.json'],
 ['分页','家居 6→12→16；终点继续滑动仍为16','device-pagination.json'],
 ['下拉刷新','手机首项换序，恢复首批 6/16','device-refresh.json'],
 ['搜索和详情','卫衣4项；详情对应；返回保持筛选','device-search.json'],
 ['空结果与重启','无结果提示；重启恢复精选6/64','device-search / reset'],
 ['逻辑边界','8组测试通过，0失败','unit-tests.tap'],
 ],[80,WIDTH-206,126])),
 ('h','2 自动测试覆盖'),
 ('p','数据：64 个唯一 ID、各类数量、整数价格、本地图片存在。分页：遍历全部五类至最终终点、无重复、末页不足 6 件。搜索：去空格、品类约束、无匹配和恢复。控制器：并发重复触底、刷新取消旧分页、快速选择、重复刷新、异常重试及销毁后无回写。数据源：精确追加通知、重载和监听器注销。'),
 ('h','3 未覆盖范围'),
 ('p','当前未执行真机签名安装、其他 API 等级、横屏、大字体全部档位、系统深色模式、长期运行或性能基准。界面固定浅色。未接入后台，320ms 是本地演示延迟；网络异常不是已验证场景。错误重试通过逻辑测试注入读取失败验证。'),
 ('p','LazyForEach 的实际使用由编译通过的源码核对，设备布局可见首屏部分商品；本报告不将可见项数量宣称为内存或性能测量值。')
 ],
 [
 ('h','4 分类与列表截图'),
 ('images',(['category-featured','category-phone','category-clothing'],['精选','手机','服饰'],218)),
 ('images',(['category-style','category-home','pagination-end'],['穿搭','家居','分页后已经到底'],218)),
 ('small','以上截图来自本次实际应用和 Pura 90 模拟器，原图为 1320×2856，保存于交付/运行截图。系统状态栏时间是模拟器时间，不作为主机验收日期。')
 ],
 [
 ('h','5 刷新、搜索与详情截图'),
 ('images',(['refresh-before','refresh-after','detail'],['刷新前：手机第一批','刷新后：顺序变化，6/16','搜索结果商品的详情'],218)),
 ('images',(['search-results','search-empty','final-home'],['卫衣搜索：4件','无匹配商品','冷启动恢复：首页'],218)),
 ('small','手机刷新首项由 phone-0-0 变为 phone-3-0。原始 JSON 中保留 before/after ID 与计数；截图是运行结果的补充，不能代替源代码和构建记录。')
 ]
]
make('校园好物项目分析文档','01-分析文档',analysis)
make('校园好物系统设计文档','02-设计文档',design)
make('校园好物代码说明与运行指南','03-代码说明',code)
make('校园好物测试与验收记录','04-测试记录',tests)
hap=ROOT/'交付/应用/CampusMall-api24-unsigned.hap'
manifest=dict(checkedAt=datetime.now().astimezone().isoformat(),app='CampusMall',bundle='com.example.campusmall',api=24,unitTests=dict(passed=8,failed=0),deviceTests=records,hapSha256=hashlib.sha256(hap.read_bytes()).hexdigest(),sourceRoot=str(ROOT/'CampusMall'),buildRoot=r'D:\HarmonyProjects\CampusMall',limitations=['local emulator only','unsigned HAP','offline simulated catalogue','not submitted to course platform'])
(ROOT/'交付/验收清单.json').write_text(json.dumps(manifest,ensure_ascii=False,indent=2),encoding='utf-8')
print(f'Created four verified reports and evidence manifest: {OUT}')
