---
name: charls-sarcopenia-replication
description: 复现 CHARLS 生命历程体力活动与老年肌少症的横断面研究（BMC Geriatrics 2026;26:153）。当用户要求用 CHARLS 数据做"体力活动×肌少症"复现、按 AWGS 2019 判定肌少症、构建 4 暴露×5 结局×4 模型的逐步调整 logistic 回归、画森林图，或要产出 BMC 双栏版式的英文稿件 PDF、补充材料（Table S1–S3、Fig. S1）、投稿用 docx/TIFF 时使用。入口语：**「开始CHARLS分析」**（用户这样说就从头开始走这套流程）。触发词：开始CHARLS分析、开始 CHARLS 分析、CHARLS 肌少症复现、生命历程体力活动、AWGS 2019、sarcopenia replication、BMC Geriatrics 版式、数据预览。
agent_created: true
---

# CHARLS 生命历程体力活动 × 肌少症复现

## 这个 skill 做什么

把 BMC Geriatrics 2026;26:153（Huang et al., CHARLS 2014 生命历程 × 2015 体检 →
肌少症）的分析链完整复现一遍，并产出**一整套可投稿的材料**：正文 PDF、补充材料
PDF、可编辑表格 docx、600 dpi 图 TIFF。

用户说**「开始CHARLS分析」**，意思就是从第 0 步开始把这套流程跑完，只在那两道
闸门停下来问；不用再回头问"要做什么"。

固定 **九个步骤**，脚本在 `scripts/`，全部可重跑：

| 步骤 | 脚本 | 产出 | 要不要停下来等用户 |
|---|---|---|---|
| 0 准备确认 | `00_check_data.R`（必要时 `prep_data.R`） | `results/prep_check.md`、`data_check.csv` | **要**，逐项确认环境 |
| 1 数据处理 | `01_cohort.R` | `data/analytic.rds`、`data/excluded.rds`、`table1_full.csv`、`cohort_flow.csv` | 要 |
| 1.5 数据确认 | `01b_data_review.R` | `data/analytic_clean.csv`、`data_preview.md/.html`、`data_dictionary.csv` | **要**，理解并认可数据后才能继续 |
| 2 逐步调整 logistic 回归 | `02_models.R` | `models_long.csv`（80 个估计）、`table2_full.csv` | 要 |
| 2b 补充表 | `02b_supp.R` | `supp_S2.csv`（亚组）、`supp_S3.csv`（分析 vs 排除样本） | 可合并汇报 |
| 3 森林图 | `03_forest.R` | `fig1_forest.png`、`fig_forest_vs_published.png` | 要 |
| 3b 流程图 | `03b_flow_chart.R` | `figS1_flow.png/.tif`（Fig. S1） | 可合并汇报 |
| 4 装配稿件 | `04_manuscript.py` | `manuscript.json` + `supplementary.json` | 可合并汇报 |
| 5 渲染 PDF | `05_render_pdf.py` | `manuscript.pdf`、`supplementary.pdf` | 交付 |
| 6 投稿文件 | `06_export_submission.py` | `tables.docx`、`fig1_forest.tif` | 交付 |

**第 0 步和第 1.5 步是两道闸门，没有用户明确确认不得越过。**

### 课堂图表验收

旧项目若缺少 survey_counts.csv，从 01 重跑。02b 必须重新生成四档教育和五行 PA 的 S3。第 6 步导出后运行 07_check_layout.py，失败时检查上游数据和表格顺序。不得用论文数字替换模型结果。

逐页对照论文第 5–7 页和附件。五表正文行数依次为 34、25、25、25、30。检查表头、缩进、脚注、置信区间与数字有无重叠。Fig. 1 应有 25 行、两组 0/1/2 线性刻度、交替底色、右侧四色图例。图中沿用 Table 2 的 LMP 和 Possible sarcopenia。Fig. S1 应有两期入口和两组排除框。汇报时分开说明版式、实际样本差异和对照组定义，不能把结构检查通过表述成逐像素一致。

### 交付清单（对齐原文的 2 表 1 图 + 补充材料）

| 文件 | 内容 |
|---|---|
| `results/manuscript.pdf` | 正文：Table 1、Table 2、Fig. 1，BMC 双栏版式 |
| `results/supplementary.pdf` | 补充材料 4 页：Table S1、S2、S3、Fig. S1，页码 S1–S4 |
| `results/tables.docx` | 五张表的三线表可编辑版 |
| `results/fig1_forest.tif`、`figS1_flow.tif` | 600 dpi LZW，投稿用 |

**Table S1 是正文 Table 2 的重复**——原文就是这样：期刊要求表格单独提交，
所以补充材料里又放了一份。照做即可，不要自作聪明删掉或合并。

原文另外两个补充文件是 CHARLS 官方 CodeBook（2015 版 1,222 页、Life History 版
1,102 页），属于数据手册，**不复现**。

---

## 一、沟通规范（面向初学者，优先级最高）

使用本 skill 的人**大概率不会用命令行**，也没有 R 基础。因此：

1. **所有操作都由你在对话里执行**。不要让用户自己开 PowerShell / 终端敲命令。
   需要装什么、解压什么、设什么变量，你说一句"我来做"，然后调用工具完成。
2. **不要甩命令给用户**。确实需要用户动手时（例如安装 R），只给：
   - 一个下载链接
   - 一句"装完回来说一声就行"
   - 不要给"请配置 PATH"「请设置环境变量」这类话。
3. **不用术语，或术语后面立刻用大白话解释**。例如：
   - 不说"拟合逐步调整 logistic 回归"，说"分四层依次校正混杂因素，看关联会不会消失"。
   - 不说"SMI 性别特异第 20 百分位"，说"按男女各自的第 20 百分位划线，低于它算肌肉量不足"。
4. **每步汇报要带数字**：多少人、占多少比例、OR 是多少、和原文差多少。不要只说"已完成"。
5. **用表格汇报**，不要长段落。用户看的是一屏，不是一段话。

## 二、安装（用户只需要复制一句话发给你）

用户把下面这段贴进任意一个新对话，你（WorkBuddy）负责执行：

> 请把 https://github.com/JM-CUHK/charls-sarcopenia-replication 装成 WorkBuddy 技能：
> 下载这个 zip：
> https://github.com/JM-CUHK/charls-sarcopenia-replication/archive/refs/heads/main.zip
> 解压后把顶层目录 charls-sarcopenia-replication-main 改名为 charls-sarcopenia-replication。
> 移到 WorkBuddy 技能目录（按你所在系统判断：macOS/Linux 是 `~/.workbuddy/skills/`，
> Windows 是 `%USERPROFILE%\.workbuddy\skills\`），确认该目录下直接有 `SKILL.md`，
> 最后告诉我装好了。

你需要做的：

1. 下载 `https://github.com/JM-CUHK/charls-sarcopenia-replication/archive/refs/heads/main.zip`
2. 解压。将顶层目录名末尾的 `-main` 去掉。
3. 移到 WorkBuddy 技能目录。**先判断系统再拼路径，不要照抄 Windows 路径**：
   - macOS / Linux：`~/.workbuddy/skills/`（即 `$HOME/.workbuddy/skills/`）
   - Windows：`%USERPROFILE%\.workbuddy\skills\`（即 `C://Users//<用户名>//.workbuddy//skills//`）
   - 不确定时先 `ls ~/.workbuddy` 探一下，目录存在就用它
4. 检查 `SKILL.md` 在目录根、`scripts/` 下有 **12 个脚本**（含 `02b_supp.R`、
   `03b_flow_chart.R`、`06_export_submission.py`、`07_check_layout.py`）
5. 告诉用户：**关掉这个对话、新开一个**，技能才会被加载

使用 main 分支的压缩包。旧 Release 不含新版排版和检查脚本。

---

## 三、第 0 步：准备确认（第一道闸门）

### 3.1 先自己跑检查，再向用户汇报

```bash
Rscript <skill>/scripts/00_check_data.R <项目根目录>
```

如果提示缺 `exposure_2014` / `psu_2013`（这两个文件在原始发布包里是压缩的），
先自动跑一次解压，再重跑检查——**这一步不要让用户动手**：

```bash
Rscript <skill>/scripts/prep_data.R <项目根目录>
```

### 3.2 读 `results/prep_check.md`，用中文表格汇报

把四类检查结果转成用户看得懂的表：

| 类别 | 说明什么 |
|---|---|
| CHARLS 数据文件 | 9 个 `.dta` 在不在 |
| 变量完整性 | 需要的问卷变量在不在 |
| 软件环境 | R、R 包、Python、PyMuPDF |
| PDF 工具 | Chrome / Edge |

**不要贴原始 CSV，也不要贴英文报错**。

### 3.3 缺东西时怎么处理

| 缺什么 | 你怎么做 |
|---|---|
| CHARLS 数据 | 这是**唯一无法代为解决**的。告诉用户：数据由北京大学国家发展研究院管理，需自行申请并同意使用协议；拿到后设 `CHARLS_RAW` 指向解压目录，或把路径告诉你，你来设 |
| R 未安装 | 给 `https://cran.r-project.org/bin/windows/base/` 链接，说"装完回来说一声"，不要讲 PATH |
| R 包缺失 | 你直接跑 `install.packages()`，装完继续 |
| Python / PyMuPDF | 优先用 WorkBuddy 自带 Python；缺 PyMuPDF 就 `pip install pymupdf` |
| Chrome / Edge | 只影响最后出 PDF，前五步照常。帮用户找已装的浏览器，或用 `CHROME_PATH` 指定 |

### 3.4 停下来

汇报完**必须等用户确认**。用户说"可以""继续""没问题"才进第 1 步。

---

## 四、第 1 步：数据处理

```bash
Rscript <skill>/scripts/01_cohort.R <项目根目录>
```

跑完向用户汇报**纳入流程**（每行一个数字）：

| 步骤 | 人数 |
|---|---|
| 2014 与 2015 都完成 | 18,952 |
| 2015 存活 | 18,675 |
| 有体格检查 | 15,105 |
| 年龄 ≥60 岁 | 7,525 |
| 肌少症指标齐全 | 6,643 |
| 协变量完整 | 6,635 |

再报三分类结局的人数与占比。**不要报 OR**，这一步还没有 OR。

汇报完等确认，但可以直接说"接着做第 1.5 步"——第 1.5 步是必过的闸门。

---

## 五、第 1.5 步：数据确认（第二道闸门，最容易漏）

### 5.1 目的

在跑任何回归之前，让用户**看见**分析用的到底是一张什么表：一行一个人、哪些变量、
怎么编码、有多少缺失。用户认可之后再分析，避免"跑完了才发现口径不对"。

### 5.2 执行

```bash
Rscript <skill>/scripts/01b_data_review.R <项目根目录>
```

产出：

| 文件 | 给谁看 |
|---|---|
| `data/analytic_clean.csv` | 用户自己拿 Excel 打开看（6,635 行 × 32 列） |
| `results/data_preview.md` | **你读这个，然后在对话里复述** |
| `results/data_preview.html` | 用 `present_files` 打开给用户看，排版好的 |
| `results/data_dictionary.csv` | 变量字典，机器读 |

### 5.3 汇报什么

至少覆盖这五块，用表格：

1. **人群**：N、年龄 mean ± SD、性别/教育/城乡构成
2. **暴露**：四个年龄段各自的人数与占比，并说明**可以重叠**、从未活动的有多少人
3. **结局**：无 / 可能肌少症 / 肌少症 三档的人数与占比
4. **样例**：前 5–10 行，让人一眼看出表长什么样
5. **缺失**：哪些变量有缺失、缺多少

然后**逐个解释关键变量**（这是初学者最需要的）：

- 主结局 `sarcopenia`：0/1，按 AWGS 2019 判定
- 主暴露 `pa_any`：一生中是否规律活动过
- 三个年龄段暴露：分别对应 0–40、41–65、65 岁以后
- SMI：骨骼肌质量指数，kg/m²

### 5.4 停下来，明确问四个问题

1. 人群规模和构成对不对？
2. 四组暴露的定义能不能接受（年龄段可重叠）？
3. 结局分布合不合理（肌少症约 13%）？
4. 变量有没有要增删的？

**用户没有明确说"可以"，不要跑第 2 步。** 如果用户想改口径，先改 `01_cohort.R`
再回到 5.2 重跑，不要带着疑问往下走。

---

## 六、第 2–6 步

```bash
Rscript <skill>/scripts/02_models.R        <项目根目录>
Rscript <skill>/scripts/02b_supp.R         <项目根目录>
Rscript <skill>/scripts/03_forest.R        <项目根目录>
Rscript <skill>/scripts/03b_flow_chart.R   <项目根目录>
python  <skill>/scripts/04_manuscript.py   <项目根目录>
python  <skill>/scripts/05_render_pdf.py   <项目根目录>
python  <skill>/scripts/05_render_pdf.py   <项目根目录> <项目根目录>/results/supplementary.json
python  <skill>/scripts/06_export_submission.py <项目根目录>
python  <skill>/scripts/07_check_layout.py <项目根目录>
```

**解释器用第 0 步挑好的那个**：读 `<项目根目录>/results/python_path.txt`，
里面是第 0 步确认过、能 `import pymupdf` 的那个解释器。直接用 `python` 有可能
挑到另一个没装 PyMuPDF 的环境，第 5 步就会挂。

`05_render_pdf.py` 的输出文件名跟着 json 名走：`manuscript.json` → `manuscript.pdf`，
`supplementary.json` → `supplementary.pdf`。所以第 5 步要跑两次。

- **第 2 步**报：80 个估计已拟合，主结局 4 个 OR 是多少，与原文差多少。
- **第 2b 步**报：亚组表有几个 `NAd` 格子（表示该亚组人太少），以及分析样本与被
  排除者的年龄差、性别构成差——这两个数字最能说明有没有选择偏倚。
- **第 3 步**报：三张图各画了什么，主图在最终 PDF 里的尺寸。
- **第 3b 步**报：流程图链条（18,952 → … → 最终 n）和每一步排除人数。
- **第 4–6 步**一起报：正文几页、补充材料几页、五张表在 `tables.docx` 里、
  两张 TIFF 的像素与 dpi，然后用 `present_files` 打开两个 PDF。

### 补做某一步

前面几步都跑过、只想重出补充材料时，按依赖关系补：

| 想重出 | 至少要重跑 |
|---|---|
| Table S2 / S3 | `02b_supp.R` → `04_manuscript.py` → `05_render_pdf.py supplementary.json` |
| Fig. S1 | `03b_flow_chart.R` → `04_manuscript.py` → `05_render_pdf.py supplementary.json` |
| docx / TIFF | `06_export_submission.py` |
| 只改版式（页码、字体、表注） | `04_manuscript.py` → `05_render_pdf.py`（两个都要） |

---

## 七、路径配置

原始 CHARLS 数据的位置由环境变量 `CHARLS_RAW` 指定，指向含 `CHARLS2011/`、
`CHARLS2013_Dataset.zip`、`CHARLS2015/` 的那一层目录。

未设置时脚本会依次探测 `F:/CHARLS`、`C:/CHARLS`、`D:/CHARLS`、`E:/CHARLS`、
`./CHARLS`、`../CHARLS`、`/data/CHARLS`、`~/CHARLS` 以及这些下面的
`test/`、`data/`、`raw/`、`原始数据/` 子目录，并且**要求该目录下确实有
`CHARLS2015/` 之类的波次文件夹**才算命中——否则父目录会被误选中，
结果是一堆文件报"不存在"却说不清原因。

全部落空时第 0 步不会崩，而是照常写 `prep_check.md`，第一条就写"没找到数据文件夹，
把路径告诉我"。**不要为此去改脚本源码，也不要让用户去设环境变量——你在会话里设。**
用户报的路径如果是 `.../CHARLS` 但数据在 `.../CHARLS/test`，按后者设。

## 八、作者信息

**本 skill 不含任何作者姓名、单位、邮箱**，`04_manuscript.py` 默认输出占位符
`[First author]` / `[Department], [Institution]` / `[email]`，并在终端提示。

第一次运行前，把 `assets/author.example.json` 复制到
`<项目根目录>/config/author.json` 再填真实信息：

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

字段可只填一部分，其余自动用占位符补齐。没有这个文件也能跑，但 PDF 上会是占位符，
**不要拿它投稿**。到第 4 步时要主动问用户要不要填。

## 九、需要的数据

```
$CHARLS_RAW/
├── 2014 CHARLS Life History Survey/
│   └── Health_History.zip → data/lh2014/Health_History.dta   # 暴露
├── CHARLS2013_Dataset.zip → data/w2013/{PSU,Demographic_Background}.dta
├── CHARLS2011/demographic_background.dta    # bd001 教育（最全）
├── CHARLS2015/
│   ├── Biomarker.dta               # 握力/身高/体重/步速/椅子/平衡
│   ├── Demographic_Background.dta  # 性别 ba000_w2_3、出生年 ba004_w3_1、婚姻 be001
│   ├── Sample_Infor.dta            # died
│   ├── Health_Status_and_Functioning.dta  # da049 睡眠、da059/da061 吸烟、da067 饮酒
│   ├── Household_Income.dta        # ge006..ge010_10 人均支出
│   └── Household_Member.dta        # 家庭规模
```

## 十、关键分析口径

这些口径是逐条试错定下来的，**改任何一条都会让结果偏离原文**，详见
`references/paper_targets.md`。

- **ID 对齐**：2011 是 11 位 ID，需
  `paste0(substr(ID,1,9),"0",substr(ID,nchar(ID)-1,nchar(ID)))` 补成 12 位。
- **暴露**：`hc023s1==1` 为"曾规律活动"；`hc024_1_s1..s3 / s4..s5 / s6..s7`
  分别对应 0-40 / 41-65 / >65 岁；三档可重叠，`Ever` = 任一年龄段。
- **身高**：39 条以米录入（1.51），必须在"有体格检查记录"筛选后立刻
  `ifelse(height<100 & >3, ×100)`，再限 120–220；否则 SMI 出现 −18,495。
- **步速**：用 **4 m 折算**（`4/时间`），不是 2.5 m；再清理 `<0.1 | >2.5` 的离谱值。
  2.5 m 口径会让 LMP 命中 85%。
- **SMI**：`0.193×weight + 0.107×height(cm) − 4.157×sex − 0.037×age − 2.631`
  （男=1，女=2），`ASM/身高²`；低肌肉量 = 性别特异**样本内第 20 百分位**。
- **LMP**：`步速(4m)<1.0 | 椅子≥12s | SPPB≤9`。SPPB 含平衡项，
  **平衡缺失时只丢 SPPB 项，不要把整条判定置 NA**（否则 6 例被静默归入非肌少症）。
- **吸烟**：`da061==2` 是"已戒烟"，必须计为**不吸烟**；否则吸烟率虚高到 44%。
- **教育**：3 分类，`edu_raw 1-4 / 5 / ≥6` → 初中以下 / 初中 / 高中及以上。
- **协变量**：年龄、性别、城乡、教育、人均支出四分位、婚姻、吸烟、饮酒、睡眠(<7h)。
- **表 1**：`年龄/性别/城乡/教育/支出四分位/婚姻/睡眠/吸烟/饮酒/PA` 十组，
  列 = All + 三分类 + P 值；连续变量 ANOVA，分类变量卡方，PA 各档对余下做卡方。

## 十一、复现靶子

`02_models.R` 会自动比对原文 Table 2（Model 4 的 20 个 OR），输出
`results/model_vs_published.csv`。当前实测 **mean |diff| = 0.13，max 0.44，
方向一致 14/20**。偏差集中在 **LMP 与 Possible sarcopenia** 两个结局——
原文这两列本身与它自己的 LMM/LMS 不同调（详见 `references/paper_targets.md`）。
`Sarcopenia` 这个主结局吻合最好（4 个暴露的 OR 分别差 0.06/0.10/0.03/0.02）。

若某次运行 mean |diff| 明显变大（>0.20），说明上游口径被改坏了，先查身高单位、
步速口径、吸烟编码这三处。

## 十二、已知的原文问题

原文有 6 处内部矛盾或不可复现处，**不要在复现结果里替它圆回来**，照实报告：
见 `references/paper_targets.md` 的"原文问题"一节。

## 十三、排错

- R 在 Windows 下写 CSV：**表头用英文**，中文列名会乱码。
- 图内文字**一律英文**，中文在默认设备渲染成方块。
- `transmute` 里同名列会互相覆盖：`edu3 = as.integer(edu3)` 之后再
  `as.character(edu3)` 拿到的是新整数列。标签列一律用 `d$edu3` 显式引用。
- `left_join` 报 `communityID` 不存在：demo 表没选该列，从 outcome 组件带入。
- `as.formula` 空 rhs 报错：`rhs <- if (nzchar(trimws(cov))) paste(...) else x`。
- PDF 第 2 页正文重复：Chrome 对 `column-span: all` 有缺陷，
  必须**交替输出独立 `.cols` 块与 `.span` 块**，不能嵌套。
- 双栏高度不均：`.cols > *` 全设 `break-inside: avoid-column` 会让段落无法跨栏，
  只对 `h2/h3` 设即可。
- 图注过长会把图挤到下一页：180 mm 宽下图注每行约 150 字符，
  **超过 300 字符就变成 3 行**，第 4 页放不下。
- `05_render_pdf.py` 报 `relative path can't be expressed as a file URI`：
  传项目根目录时用绝对路径（脚本已 `.resolve()`）。

## 十四、资源

- `scripts/00_check_data.R` — 准备确认（数据 + 变量 + 环境 + 浏览器）
- `scripts/prep_data.R` — 从原始压缩包解出两个源文件（幂等）
- `scripts/01_cohort.R` — 人群 / 暴露 / 结局 / 协变量 / Table 1
- `scripts/01b_data_review.R` — 导出可读数据表、变量字典、预览页
- `scripts/02_models.R` — 4 暴露 × 5 结局 × 4 模型
- `scripts/02b_supp.R` — Table S2（亚组）、Table S3（分析 vs 排除样本）
- `scripts/03_forest.R` — 森林图
- `scripts/03b_flow_chart.R` — 队列流程图（Fig. S1）
- `scripts/04_manuscript.py` — 装配正文 + 补充材料
- `scripts/05_render_pdf.py` — 渲染 PDF（正文、补充材料各跑一次）
- `scripts/06_export_submission.py` — docx 三线表 + 600 dpi TIFF
- `assets/bmc_template.html` — BMC 双栏 CSS 模板（A4，17/15/16mm 页边距，Times 9.4pt）
- `assets/references.json` — 原文 50 条参考文献
- `assets/author.example.json` — 作者信息模板
- `references/paper_targets.md` — 原文全部靶值、口径依据、6 处问题
