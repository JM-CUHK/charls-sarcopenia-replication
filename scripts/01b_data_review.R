# =============================================================================
# 01b_data_review.R  —  STEP 1.5  (run AFTER 01_cohort.R, BEFORE 02_models.R)
#   Turns the analytic file into something a human can actually read:
#     data/analytic_clean.csv          one row per person, plain names
#     results/data_dictionary.csv      machine-readable dictionary
#     results/data_preview.md          Chinese hand-off note (read this first)
#     results/data_preview.html        same content, for on-screen review
#   Nothing is modelled here. The point is to let the user see and approve the
#   data before any regression is run.
# Usage: Rscript 01b_data_review.R [PROJECT_ROOT]
# =============================================================================

suppressPackageStartupMessages({ library(dplyr); library(tidyr) })

args <- commandArgs(trailingOnly = TRUE)
ROOT <- if (length(args) >= 1) args[1] else "F:/CHARLS/sarcopenia_replicate"
DATA <- file.path(ROOT, "data")
RES  <- file.path(ROOT, "results")
dir.create(RES, recursive = TRUE, showWarnings = FALSE)

f <- file.path(DATA, "analytic.rds")
if (!file.exists(f)) {
  stop("analytic.rds not found. Run 01_cohort.R first.", call. = FALSE)
}
d <- readRDS(f)
say <- function(...) cat(paste0(...), "\n", sep = "")

# ------------------------------------------------------------------ 1. export
# Codes are kept because that is what the models use; *_label columns are added
# so the file is readable when opened in Excel.
clean <- d %>%
  transmute(
    id                 = ID,
    sex                = as.integer(d$sex),
    sex_label          = as.character(d$sex_f),
    age                = d$age,
    edu3               = as.integer(d$edu3),
    edu_label          = as.character(d$edu3),
    urban              = as.integer(d$urban == "Urban"),
    urban_label        = as.character(d$urban),
    marital2           = as.integer(d$marital2),
    marital_label      = as.character(d$marital2),
    pce_q              = d$pce_q,
    smoke              = d$smoke,
    drink              = d$drink,
    sleep_lt7          = d$sleep_lt7,
    pa_any             = d$pa_raw,
    pa_0_40            = d$pa_0_40,
    pa_41_65           = d$pa_41_65,
    pa_65p             = d$pa_65p,
    height_cm          = d$height,
    weight_kg          = d$weight,
    grip_kg            = d$grip,
    gait_4m_mps        = d$gait_4m,
    chair_s            = d$chair_time,
    sppb               = d$sppb,
    SMI                = d$SMI,
    low_muscle_mass    = d$LMM,
    low_muscle_strength= d$LMS,
    low_phys_perf      = d$LMP,
    sarc3              = as.integer(d$sarc3),
    sarc_label         = as.character(d$sarc3),
    sarcopenia         = d$sarc_bin,
    possible_sarcopenia= d$poss_bin
  )

csv_out <- file.path(DATA, "analytic_clean.csv")
write.csv(clean, csv_out, row.names = FALSE, fileEncoding = "UTF-8")
show <- clean
show$SMI <- round(show$SMI, 2)
say("Rows: ", nrow(clean), "  Columns: ", ncol(clean))
say("Saved: ", csv_out)

# -------------------------------------------------------------- 2. dictionary
meta <- tribble(
  ~variable,             ~label_en,                    ~label_zh,          ~type,       ~coding,
  "id",                  "Participant ID",             "个人编号",          "字符",      "CHARLS 12 位 ID",
  "sex",                 "Sex",                        "性别",              "分类",      "1=男，2=女",
  "sex_label",           "Sex (label)",                "性别（文字）",       "字符",      "Male / Female",
  "age",                 "Age in 2015",                "年龄（2015 年）",    "连续",      "岁，范围 60-94",
  "edu3",                "Education, 3 groups",        "教育程度（三分类）",  "分类",      "1=初中以下，2=初中，3=高中及以上（按 edu_raw 1-4 / 5 / ≥6）",
  "edu_label",           "Education (label)",          "教育程度（文字）",    "字符",      "见 edu3",
  "urban",               "Residence",                  "城乡",              "二分类",    "1=城镇，0=农村",
  "urban_label",         "Residence (label)",          "城乡（文字）",       "字符",      "Urban / Rural",
  "marital2",            "Marital status",             "婚姻状况",          "二分类",    "1=在婚，0=其他",
  "marital_label",       "Marital status (label)",     "婚姻状况（文字）",    "字符",      "Married / Other",
  "pce_q",               "Per-capita expenditure, quartile", "人均支出四分位", "序数",   "1=最低，4=最高",
  "smoke",               "Current smoking",            "现在吸烟",          "二分类",    "1=是，0=否（已戒烟计为否）",
  "drink",               "Current alcohol drinking",   "现在饮酒",          "二分类",    "1=是，0=否",
  "sleep_lt7",           "Sleep < 7 h per night",      "睡眠不足 7 小时",    "二分类",    "1=是，0=否",
  "pa_any",              "Physically active at any life stage", "任何阶段体力活动", "二分类", "1=有，0=从不（主暴露）",
  "pa_0_40",             "Active at age 0-40",         "0-40 岁有体力活动",  "二分类",    "1=有，0=无",
  "pa_41_65",            "Active at age 41-65",        "41-65 岁有体力活动", "二分类",    "1=有，0=无",
  "pa_65p",              "Active after age 65",        "65 岁以后有体力活动", "二分类",    "1=有，0=无",
  "height_cm",           "Height",                     "身高",              "连续",      "厘米，已剔除 120-220 之外",
  "weight_kg",           "Weight",                     "体重",              "连续",      "公斤",
  "grip_kg",             "Grip strength",              "握力",              "连续",      "公斤，取最大值",
  "gait_4m_mps",         "Usual gait speed (4 m)",     "步速（4 米）",       "连续",      "米/秒",
  "chair_s",             "Chair-stand time",           "椅子站立时间",       "连续",      "秒",
  "sppb",                "Short Physical Performance Battery", "SPPB 总分", "序数",     "0-12 分",
  "SMI",                 "Skeletal muscle mass index", "骨骼肌质量指数",     "连续",      "kg/m²",
  "low_muscle_mass",     "Low muscle mass",            "低肌肉量",          "二分类",    "1=是（SMI≤同性别第 20 百分位）",
  "low_muscle_strength", "Low muscle strength",        "低肌肉力量",        "二分类",    "1=是（握力<28/18 kg）",
  "low_phys_perf",       "Low physical performance",   "低躯体功能",        "二分类",    "1=是（步速<1.0 或 椅子≥12s 或 SPPB≤9）",
  "sarc3",               "Sarcopenia category",        "肌少症三分类",       "分类",      "0=无，1=可能肌少症，2=肌少症",
  "sarc_label",          "Sarcopenia category (label)","肌少症三分类（文字）", "字符",     "见 sarc3",
  "sarcopenia",          "Sarcopenia (binary)",        "肌少症（是/否）",    "二分类",    "1=是，0=否（主结局）",
  "possible_sarcopenia", "Possible sarcopenia",        "可能肌少症",        "二分类",    "1=是，0=否"
)

dict <- meta %>%
  mutate(
    n          = nrow(clean),
    n_missing  = vapply(variable, function(v) sum(is.na(clean[[v]])), integer(1)),
    pct_missing= round(100 * n_missing / n, 1)
  )

write.csv(dict, file.path(RES, "data_dictionary.csv"), row.names = FALSE)
say("Saved: ", file.path(RES, "data_dictionary.csv"))

# ------------------------------------------------------------- 3. description
pct <- function(x) sprintf("%.1f%%", 100 * mean(x == 1, na.rm = TRUE))
ZH <- c("Male" = "男", "Female" = "女",
        "Less than middle school" = "初中以下", "Middle school" = "初中",
        "High school and above" = "高中及以上",
        "Urban" = "城镇", "Rural" = "农村",
        "Married" = "在婚", "Other" = "其他",
        "Non-sarcopenia" = "无肌少症", "Possible sarcopenia" = "可能肌少症",
        "Sarcopenia" = "肌少症")
zh <- function(x) ifelse(x %in% names(ZH), unname(ZH[x]), x)

tab <- function(v) {
  t <- table(clean[[v]], useNA = "no")
  data.frame(label = zh(names(t)), n = as.integer(t),
             pct = sprintf("%.1f%%", 100 * as.integer(t) / sum(t)),
             stringsAsFactors = FALSE)
}
t_sex   <- tab("sex_label")
t_edu   <- tab("edu_label")
t_urban <- tab("urban_label")
t_sarc  <- tab("sarc_label")

age_sd <- sprintf("%.1f ± %.1f", mean(clean$age, na.rm = TRUE), sd(clean$age, na.rm = TRUE))

expo <- data.frame(
  group = c("任何阶段有活动", "0-40 岁", "41-65 岁", "65 岁以后"),
  n     = c(sum(clean$pa_any == 1), sum(clean$pa_0_40 == 1),
            sum(clean$pa_41_65 == 1), sum(clean$pa_65p == 1)),
  stringsAsFactors = FALSE
)
expo$pct <- sprintf("%.1f%%", 100 * expo$n / nrow(clean))

n_pa_never <- sum(clean$pa_any == 0)
n_sarc     <- sum(clean$sarcopenia == 1)
n_poss     <- sum(clean$possible_sarcopenia == 1)

# ---------------------------------------------------------------- 4. markdown
md_tab <- function(df, cols, heads) {
  sub <- df[, cols, drop = FALSE]
  sub[] <- lapply(sub, function(x) zh(as.character(x)))
  c(paste0("| ", paste(heads, collapse = " | "), " |"),
    paste0("|", paste(rep("---", length(heads)), collapse = "|"), "|"),
    apply(sub, 1, function(r) paste0("| ", paste(r, collapse = " | "), " |")))
}

miss_rows <- dict %>% filter(n_missing > 0) %>% arrange(desc(pct_missing))

md <- c(
  "# 数据预览：分析用的这张表长什么样", "",
  paste0("- 生成时间：", format(Sys.time(), "%Y-%m-%d %H:%M")),
  paste0("- 数据文件：`data/analytic_clean.csv`（", nrow(clean), " 行 × ",
         ncol(clean), " 列，一行一个人）"),
  paste0("- 变量字典：`results/data_dictionary.csv`"),
  "",
  "## 一、纳入人群", "",
  paste0("共 **", nrow(clean), "** 人，全部为 2015 年体检且年龄 ≥60 岁、关键变量完整的受访者。"),
  paste0("年龄 ", age_sd, " 岁。"), "",
  "| 特征 | 分组 | 人数 | 占比 |", "|---|---|---|---|",
  paste0("| 性别 | ", t_sex$label, " | ", t_sex$n, " | ", t_sex$pct, " |"),
  paste0("| 教育 | ", t_edu$label, " | ", t_edu$n, " | ", t_edu$pct, " |"),
  paste0("| 城乡 | ", t_urban$label, " | ", t_urban$n, " | ", t_urban$pct, " |"),
  "",
  "## 二、暴露：生命历程体力活动", "",
  "| 组别 | 人数 | 占比 |", "|---|---|---|",
  paste0("| ", expo$group, " | ", expo$n, " | ", expo$pct, " |"),
  "",
  paste0("四个年龄段可以重叠，所以各段人数相加会超过总数。从未报告活动（PA Never）的有 **",
         n_pa_never, "** 人。"),
  "",
  "## 三、结局：肌少症", "",
  "| 分类 | 人数 | 占比 |", "|---|---|---|",
  paste0("| ", t_sarc$label, " | ", t_sarc$n, " | ", t_sarc$pct, " |"),
  "",
  paste0("判定依据 AWGS 2019：低肌肉量 + 低肌肉力量或低躯体功能。",
         "肌少症 ", n_sarc, " 人，可能肌少症 ", n_poss, " 人。"),
  "",
  "## 四、前 10 行样例", "",
  md_tab(utils::head(show, 10),
         c("id", "sex_label", "age", "edu_label", "urban_label",
           "pa_any", "SMI", "sarc_label"),
         c("编号", "性别", "年龄", "教育", "城乡", "曾活动", "SMI", "肌少症")),
  "",
  "## 五、变量清单", "",
  paste0("共 ", ncol(clean), " 列。完整说明见 `data_dictionary.csv`，下面列出缺失情况。"), "",
  paste0("CSV 里每个分类变量都成对出现：`sex`（数字代码，回归用）和 `sex_label`（英文标签）。",
         "标签保留英文是为了让 R / Python 直接读取时不出编码问题；中文对照就是上面几张表。"), ""
)

if (nrow(miss_rows)) {
  md <- c(md, "有缺失的变量：", "",
          "| 变量 | 中文名 | 缺失数 | 缺失比例 |", "|---|---|---|---|",
          paste0("| ", miss_rows$variable, " | ", miss_rows$label_zh, " | ",
                 miss_rows$n_missing, " | ", miss_rows$pct_missing, "% |"), "")
} else {
  md <- c(md, "所有变量均无缺失。", "")
}

md <- c(md,
  "## 六、请确认", "",
  sprintf("1. 人群规模与构成是否符合预期（%d 人，年龄 %s 岁）；", nrow(clean), age_sd),
  "2. 暴露四组的定义是否可以接受（年龄段可重叠）；",
  sprintf("3. 结局三分类的分布是否合理（肌少症 %.1f%%）；",
          100 * n_sarc / nrow(clean)),
  "4. 变量清单里有没有你不需要、或希望额外纳入的变量。",
  "",
  "确认后进入第 2 步：拟合 4 暴露 × 5 结局 × 4 模型的逐步调整 logistic 回归。"
)

writeLines(md, file.path(RES, "data_preview.md"), useBytes = TRUE)

# ------------------------------------------------------------------ 5. html
esc <- function(x) {
  x <- gsub("&", "&amp;", x, fixed = TRUE)
  x <- gsub("<", "&lt;",  x, fixed = TRUE)
  gsub(">", "&gt;", x, fixed = TRUE)
}
html_tab <- function(df, cols, heads, align = NULL) {
  th <- paste0("<th>", esc(heads), "</th>", collapse = "")
  body <- apply(df[, cols, drop = FALSE], 1, function(r) {
    paste0("<tr>", paste0("<td>", esc(zh(as.character(r))), "</td>", collapse = ""), "</tr>")
  })
  paste0("<table><thead><tr>", th, "</tr></thead><tbody>",
         paste(body, collapse = ""), "</tbody></table>")
}

html <- c(
  '<!DOCTYPE html><html lang="zh-CN"><head><meta charset="utf-8">',
  '<title>数据预览</title><style>',
  'body{font-family:-apple-system,"Segoe UI","Microsoft YaHei",sans-serif;',
  'max-width:940px;margin:32px auto;padding:0 24px;color:#1a1f24;line-height:1.65;background:#fff}',
  'h1{font-size:24px;border-bottom:2px solid #0f766e;padding-bottom:10px;margin-bottom:6px}',
  'h2{font-size:17px;margin-top:32px;color:#0f766e}',
  'table{border-collapse:collapse;width:100%;margin:12px 0;font-size:14px}',
  'th{background:#f1f5f4;text-align:left;padding:7px 10px;border-bottom:2px solid #cbd5d1;font-weight:600}',
  'td{padding:6px 10px;border-bottom:1px solid #e8eeec}',
  'tr:hover td{background:#fafcfb}',
  '.note{background:#f6f9f8;border-left:3px solid #0f766e;padding:10px 14px;margin:14px 0;font-size:14px}',
  '.ok{color:#0f766e;font-weight:600}',
  'code{background:#f1f5f4;padding:1px 5px;border-radius:3px;font-size:13px}',
  '</style></head><body>',
  '<h1>数据预览', '</h1>',
  sprintf('<p style="color:#5b6b70;font-size:13px;margin-top:2px">%s · 项目 %s</p>',
          format(Sys.time(), "%Y-%m-%d %H:%M"), esc(ROOT)),
  sprintf('<div class="note">这是进入分析前给你看的表：<b>一行一个人，共 %d 人、%d 个变量</b>。确认无误后再开始回归。</div>',
          nrow(clean), ncol(clean)),
  '<h2>一、人群构成</h2>',
  sprintf('<p>共 <b>%d</b> 人，年龄 <b>%s</b> 岁。</p>', nrow(clean), esc(age_sd)),
  html_tab(rbind(
    data.frame(g = "性别", t_sex[, c("label", "n", "pct")]),
    data.frame(g = "教育", t_edu[, c("label", "n", "pct")]),
    data.frame(g = "城乡", t_urban[, c("label", "n", "pct")])
  ), c("g", "label", "n", "pct"), c("特征", "分组", "人数", "占比")),
  '<h2>二、暴露：生命历程体力活动</h2>',
  html_tab(expo, c("group", "n", "pct"), c("组别", "人数", "占比")),
  sprintf('<div class="note">四个年龄段可以重叠，各段相加会超过总人数。从未报告活动的有 <b>%d</b> 人。</div>', n_pa_never),
  '<h2>三、结局：肌少症</h2>',
  html_tab(t_sarc, c("label", "n", "pct"), c("分类", "人数", "占比")),
  sprintf('<div class="note">AWGS 2019 判定。肌少症 <b>%d</b> 人，可能肌少症 <b>%d</b> 人。</div>',
          n_sarc, n_poss),
  '<h2>四、前 10 行样例</h2>',
  html_tab(utils::head(show, 10),
           c("id", "sex_label", "age", "edu_label", "urban_label",
             "pa_any", "SMI", "sarc_label"),
           c("编号", "性别", "年龄", "教育", "城乡", "曾活动", "SMI", "肌少症")),
  '<h2>五、变量清单</h2>',
  sprintf('<p>共 %d 列，完整说明见 <code>results/data_dictionary.csv</code>。</p>', ncol(clean))
)

if (nrow(miss_rows)) {
  html <- c(html, '<p>有缺失的变量：</p>',
            html_tab(miss_rows, c("variable", "label_zh", "n_missing", "pct_missing"),
                     c("变量", "中文名", "缺失数", "缺失比例(%)")))
} else {
  html <- c(html, '<p class="ok">所有变量均无缺失。</p>')
}

html <- c(html,
  '<h2>六、请确认</h2><ol>',
  sprintf('<li>人群规模与构成是否符合预期（%d 人，年龄 %s 岁）；</li>', nrow(clean), esc(age_sd)),
  '<li>暴露四组的定义是否可以接受（年龄段可重叠）；</li>',
  sprintf('<li>结局三分类的分布是否合理（肌少症 %.1f%%）；</li>', 100 * n_sarc / nrow(clean)),
  '<li>变量清单里有没有你不需要、或希望额外纳入的变量。</li>',
  '</ol><p>确认后进入第 2 步：4 暴露 × 5 结局 × 4 模型的逐步调整 logistic 回归。</p>',
  '</body></html>'
)

writeLines(html, file.path(RES, "data_preview.html"), useBytes = TRUE)

# ---------------------------------------------------------------- 6. console
say("")
say("--- head of analytic_clean.csv ---")
print(utils::head(clean[, c("id", "sex_label", "age", "edu_label", "urban_label",
                            "pa_any", "SMI", "sarc_label")], 5), row.names = FALSE)
say("")
say("n = ", nrow(clean), " | sarcopenia = ", n_sarc, " (",
    sprintf("%.1f", 100 * n_sarc / nrow(clean)), "%) | possible = ", n_poss,
    " | PA never = ", n_pa_never)
say("Saved: data/analytic_clean.csv, results/data_dictionary.csv,")
say("       results/data_preview.md, results/data_preview.html")
say("")
say("NEXT: show results/data_preview.md to the user and WAIT for confirmation")
say("      before running 02_models.R.")
