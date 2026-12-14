# charls-sarcopenia-replication

复现 **CHARLS 生命历程体力活动 × 老年肌少症** 横断面研究的 Codex / WorkBuddy Skill。

对应原文：Huang Y, Wang Q, Wang G, et al. *Cross-sectional associations between physical
activity and sarcopenia at different life stages: evidence from CHARLS.*
**BMC Geriatrics** 2026;26:153. doi:[10.1186/s12877-025-06938-x](https://doi.org/10.1186/s12877-025-06938-x)

从 2014 生命历程问卷 + 2015 体检数据出发，走完「人群筛选 → AWGS 2019 判定 → 逐步调整
logistic 回归 → 森林图 → BMC 双栏稿件 PDF」全链路，每一步都有可重跑脚本和自检断言。

> **只想先装上试试？** 看下一节「安装」，复制那段话发给 Codex 或 WorkBuddy 就行——不用命令行，
> 不用 git，不用装任何东西。数据另说（见「前置条件」）。

---

## 安装（3 步，不需要命令行）

### 第 1 步：复制下面这段话

```text
请把 https://github.com/JM-CUHK/charls-sarcopenia-replication 装成当前应用的技能，已有旧版时更新同名目录，保留个人配置和数据。
下载这个 zip：
https://github.com/JM-CUHK/charls-sarcopenia-replication/releases/latest/download/charls-sarcopenia-replication.zip
解压后保留顶层目录 charls-sarcopenia-replication。
安装到当前应用的用户技能目录。Codex 用 ~/.agents/skills/，WorkBuddy 用 ~/.workbuddy/skills/。
确认 charls-sarcopenia-replication/SKILL.md 和 scripts/07_check_layout.py 存在。
最后告诉我装好了。
```

### 第 2 步：粘贴到一个新的 Codex 或 WorkBuddy 对话里，发送

它会自己完成下载 → 解压 → 放到位 → 校验。
**你不需要打开 PowerShell，不需要装 git，也不需要手动改名。**

### 第 3 步：装完新开一个对话

技能清单是在会话初始化时注入的。装完这个对话里点名也能用，但**新开一个**才能让它
按语义自动匹配（你说「开始CHARLS分析」它就自己接上）。

装好后新开对话，发送 **开始CHARLS分析**。Codex 如未自动匹配，可输入 `$charls-sarcopenia-replication 开始CHARLS分析`。

---

### 装不上怎么办：手动上传 zip

1. 下载：[charls-sarcopenia-replication.zip](https://github.com/JM-CUHK/charls-sarcopenia-replication/releases/latest/download/charls-sarcopenia-replication.zip)
2. 解压。保留顶层目录 `charls-sarcopenia-replication`。
3. Codex 用户将该目录放进 `~/.agents/skills/`，新开对话。WorkBuddy 用户在左侧「专家·技能·连接器」→「技能」→ 右上角「添加技能」→「上传技能」→ 把解压出来的这个目录拖进去

> **为什么不能直接在对话里说"安装这个技能"？**
> WorkBuddy 的对话安装只能在**技能市场**里检索，本仓库没有上架市场，所以搜不到。
> 必须走上面的目录安装或 zip 上传。

### 课堂复现与验收

教学版按[参考论文](https://pmc.ncbi.nlm.nih.gov/articles/PMC12866481/)第 5–7 页及附件重排。已有项目请从 01 重新生成两期人数，随后依次运行 02、02b、03、03b、04、05（正文和补充）、06。最终运行 `python scripts/07_check_layout.py <项目根目录>`，再逐页目检。请使用 v1.2.0 或更新版本。

| 输出 | 核对重点 |
|---|---|
| Table 1 | 34 行 × 6 列，分组人数、单位、缩进及 a–c 脚注 |
| Table 2、S1、S2 | 各 25 行 × 6 列，Never 参照行、四个阶段各五项结局。S2 按性别和城乡分列 |
| Table S3 | 30 行 × 4 列，教育四档，PA 五行 |
| Fig. 1 | 双线性坐标轴、灰绿交替行、分组点形和右侧图例。区间超过 2 时显示箭头，数值列保留完整区间 |
| Fig. S1 | 两期样本合流、右侧两组排除框，根据实际筛选步骤计算人数 |

行数不含表头。森林图用正文 Table 2 的 LMP 和 Possible sarcopenia，与原图的 LMQ 和 Probable Sarcopenia 有别。仅 Ever 对比 Never，各年龄段使用该阶段未报告活动者作对照。流程图保留复现队列的五项排除原因。正文长度、字体和分页因环境而异。

### 其它安装方式

```bash
# git clone（可 git pull 更新）
git clone https://github.com/JM-CUHK/charls-sarcopenia-replication.git \
  ~/.workbuddy/skills/charls-sarcopenia-replication
```

也可以放到 `<你的分析项目>/.workbuddy/skills/charls-sarcopenia-replication/`，
提交进你自己的仓库，协作者 clone 后自动拥有（项目级）。

---

## 前置条件

| 依赖 | 说明 |
|---|---|
| Codex 或 WorkBuddy | 运行 skill 的宿主 |
| R ≥ 4.4 | 需 `haven`、`dplyr`、`tidyr`、`ggplot2`、`patchwork` |
| Python ≥ 3.9 + PyMuPDF | `pip install pymupdf`，用于渲染 PDF 与加页眉页码 |
| Chrome 或 Edge | 无头打印 HTML → PDF |
| **CHARLS 数据** | 2011 / 2013 / 2014 Life History / 2015 四波原始 `.dta`，需向[北大 CHARLS](http://charls.pku.edu.cn) 申请，**不能随仓库分发** |

没有 CHARLS 数据可以读代码、看方法，但跑不出结果。`00_check_data.R` 会逐项列出缺什么，
不会静默出错。

---

## 使用

在 Codex 或 WorkBuddy 对话里说「开始CHARLS分析」，或直接跑脚本：

```bash
# 在项目根目录执行，默认 F:/CHARLS/sarcopenia_replicate，可传参覆盖
Rscript scripts/prep_data.R        .   # 首次：从压缩包解出 3 个源文件（幂等）
Rscript scripts/00_check_data.R    .   # 第 0 步 准备确认：数据 + 变量 + R/Python + 浏览器
Rscript scripts/01_cohort.R        .   # 第 1 步 人群 / 暴露 / 结局 / 协变量 / Table 1
Rscript scripts/01b_data_review.R  .   # 第 1.5 步 导出可读数据表 + 变量字典 + 预览页
Rscript scripts/02_models.R        .   # 第 2 步 4 暴露 × 5 结局 × 4 模型
Rscript scripts/02b_supp.R         .   # 第 2b 步 亚组表 + 排除样本比较（Table S2/S3）
Rscript scripts/03_forest.R        .   # 第 3 步 森林图
Rscript scripts/03b_flow_chart.R   .   # 第 3b 步 队列流程图（Fig. S1）
python  scripts/04_manuscript.py   .   # 第 4 步 装配正文 + 补充材料
python  scripts/05_render_pdf.py   .   # 第 5 步 渲染正文 PDF
python  scripts/05_render_pdf.py   . results/supplementary.json   # 补充材料 PDF
python  scripts/06_export_submission.py .   # 第 6 步 docx 表格 + TIFF 图
```

`prep_data.R` 只做一件事：把 `Health_History.zip` 和 `CHARLS2013_Dataset.zip` 里的
`Health_History.dta`、`PSU.dta`、`Demographic_Background.dta` 解到 `<项目根>/data/`。
已存在的文件会跳过，可以反复跑。

### 三道关口

| 关口 | 产出 | 为什么要有 |
|---|---|---|
| 第 0 步 准备确认 | `results/prep_check.md` | 26 项体检，明确告诉用户缺什么、怎么补，而不是抛一段英文报错 |
| 第 1 步 数据处理 | `cohort_flow.csv` | 让人看见样本是怎么从 18,952 一路筛到 6,635 的 |
| **第 1.5 步 数据确认** | `data/analytic_clean.csv`、`data_preview.html` | **跑回归之前，先把"一行一个人"的表摊开给人看**，认可了再分析 |

第 1.5 步是这一版新加的：`01b_data_review.R` 导出一张 6,635 行 × 32 列的干净数据表
（`id / 性别 / 年龄 / 教育 / 城乡 / 三档活动 / SMI / 肌少症…`）、一份变量字典、
以及一个排版好的 HTML 预览页。skill 会停下来，逐块解释这些变量是什么意思，
确认口径无误之后才进入回归。避免"跑完了才发现定义不对"。

skill 约定的交互节奏：**每跑完一步汇报结果，确认后再进下一步**（`SKILL.md` 里写死了这条规则）。

### 目录约定

```
<项目根>/
├── data/            # 从 CHARLS 压缩包解出的分波 .dta
│   ├── lh2014/
│   └── w2013/
├── config/
│   └── author.json  # 作者信息，见下
├── results/         # 全部表格、图、稿件
└── output/          # 中间 HTML、日志、页面预览
```

原始 CHARLS 文件的路径**不再写死在脚本里**。`00_check_data.R` 和 `01_cohort.R` 顶部会解析一个
`CHARLS_RAW` 根目录，指向含 `CHARLS2011/`、`CHARLS2013/`、`CHARLS2015/` 的那一层：

```bash
# Windows（永久，新终端生效）
setx CHARLS_RAW "D:/data/CHARLS"

# Windows（仅当前窗口）
set CHARLS_RAW=D:/data/CHARLS

# Linux / macOS
export CHARLS_RAW=/path/to/CHARLS
```

不设也能跑：脚本会依次探测 `F:/CHARLS`、`C:/CHARLS`、`D:/CHARLS`、`E:/CHARLS`、
`./CHARLS`、`../CHARLS`、`/data/CHARLS`、`/mnt/data/CHARLS`、`~/CHARLS`、
`~/Documents/CHARLS`、`~/Desktop/CHARLS`、`~/Downloads/CHARLS`，命中第一个就用。
全都没命中时会给出明确的报错，告诉你该设哪个变量。
**换机器只需设一次 `CHARLS_RAW`，不用改任何一行代码。**

上面那段 `setx` / `export` 是给你自己看原理的；用 Codex 或 WorkBuddy 时不用敲，它会替你做。

---

## 作者信息（不要提交真实身份到公开仓库）

`04_manuscript.py` 默认输出占位符 `[First author]` / `[Department], [Institution]` / `[email]`。
把 `assets/author.example.json` 复制到 `<项目根>/config/author.json` 再填：

```json
{
 "running_head": "Zhang et al. Life-course physical activity and sarcopenia",
 "authors": [{"name": "San Zhang", "sup": "1", "corr": true}],
 "affiliations": {"1": "Department of ..., ..., China"},
 "corresponding": "*Correspondence: xxx@example.edu.cn",
 "contributions": "SZ conceived the study, ...",
 "acknowledgements": "The authors thank ..."
}
```

`config/` 已在 `.gitignore` 里，不会被误提交。

---

## 产出

| 文件 | 内容 |
|---|---|
| `results/prep_check.md` | 准备清单，26 项体检结果（中文） |
| `data/analytic_clean.csv` | **分析用的干净数据表**，6,635 行 × 32 列，一行一个人 |
| `results/data_dictionary.csv` | 变量字典：类型、编码、缺失数与缺失率 |
| `results/data_preview.html` | 数据预览页，排版好可直接看 |
| `results/table1_full.csv` | 基线表，6 列 × 34 行（All + 三分类 + P） |
| `results/table2_full.csv` | OR 表，4 暴露 × 5 结局 × 4 模型，论文嵌套版式 |
| `results/models_long.csv` | 80 个估计值（OR、95%CI、P、n） |
| `results/fig1_forest.png` | 表格式森林图（Unadjusted + Adjusted 双栏） |
| `results/supp_S2.csv` | 亚组分析：男/女 × 城/乡，Model 4 |
| `results/supp_S3.csv` | 分析样本（6,635）与被排除者（890）的基线比较 |
| `results/figS1_flow.png` / `.tif` | 队列流程图，180 mm 宽，600 dpi |
| `results/manuscript.json` / `.pdf` | 正文，BMC 双栏版式，含页眉页码 |
| `results/supplementary.json` / `.pdf` | 补充材料 4 页：Table S1–S3 + Fig. S1，页码 S1–S4 |
| `results/tables.docx` | 五张表的三线表可编辑版（跨页重复表头） |
| `results/fig1_forest.tif` | 投稿用图，600 dpi LZW |

---

## 复现质量

以原文 Table 2（Model 4，20 个 OR）为靶：

| 指标 | 值 |
|---|---|
| mean \|diff\| | 0.128 |
| max \|diff\| | 0.44（LMP，0–40 岁） |
| 方向一致 | 14 / 20 |
| 主结局 Sarcopenia 的 4 个 OR 偏差 | 0.06 / 0.10 / 0.03 / 0.02 |

体力活动五档分布、城乡、饮酒几乎与原文逐位吻合（82.9/3.2/12.8/8.0/17.1 vs
83.2/3.3/12.7/7.8/16.8；城乡 36.1/63.9 精确命中）。

`references/paper_targets.md` 记录了全部靶值、每条分析口径的依据，以及**原文自身的 6 处
内部矛盾**（Table 2 与自身 N 不符、正文把未调整 OR 当调整后 OR、椅子高度写错等）。
复现报告里应当如实写出，不要替原文圆场。

---

## 跨平台说明

脚本在 Windows / macOS / Linux 上都能跑，但有三处差异要知道：

| 项 | 情况 |
|---|---|
| 技能目录 | Codex `~/.agents/skills/`，WorkBuddy macOS/Linux `~/.workbuddy/skills/`；Windows `%USERPROFILE%\.workbuddy\skills\` |
| 浏览器 | 自动探 Chrome / Edge / Chromium 的 11 个常见位置；都不在就用 `CHROME_PATH` 指定 |
| PDF 字体 | 模板优先 `"Times New Roman", Times, serif`。系统没装 Times 时浏览器会回退到 Liberation Serif / DejaVu Serif，**文字能出，但行宽会轻微变化，页数可能差 1 页** |

R 的绘图用通用 `serif`，不依赖特定商业字体。

## 已知限制

- 协变量中的教育、睡眠分布无法与原文对上（原文未说明切分方式），已记入
  `references/paper_targets.md` 第 6 项
- 未使用 CHARLS 抽样权重，方差偏小
- 项目根目录默认值仍是 `F:/CHARLS/sarcopenia_replicate`，但每一步都接受命令行参数覆盖
  （`Rscript scripts/01_cohort.R /your/project/root`），无需改代码

---

## License

脚本与文档以 MIT 协议发布。参考文献列表来自原文，版权归原作者与期刊所有。
CHARLS 数据的使用须遵守北京大学国家发展研究院的数据使用协议。
