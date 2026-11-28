# =============================================================================
# 00_check_data.R  —  Data completeness check (run this FIRST)
# Verifies every file + every variable the pipeline needs.
# Usage: Rscript 00_check_data.R [PROJECT_ROOT]
# Output: <root>/results/data_check.csv  and console table
# =============================================================================

suppressPackageStartupMessages(library(haven))

args <- commandArgs(trailingOnly = TRUE)
ROOT <- if (length(args) >= 1) args[1] else "F:/CHARLS/sarcopenia_replicate"
DATA <- file.path(ROOT, "data")
RES  <- file.path(ROOT, "results")
dir.create(RES, recursive = TRUE, showWarnings = FALSE)

# ---- locate the raw CHARLS release -----------------------------------------
# Point the CHARLS_RAW environment variable at the folder that contains
# CHARLS2011/ CHARLS2013/ CHARLS2015/ ...  If it is unset a few common
# locations are probed, so the scripts still run out-of-the-box on the
# author's machine. See README "Path configuration".
charls_raw <- function() {
  p <- Sys.getenv("CHARLS_RAW", unset = "")
  if (nzchar(p) && dir.exists(p)) return(normalizePath(p, winslash = "/"))
  cand <- c("F:/CHARLS", "C:/CHARLS", "D:/CHARLS", "E:/CHARLS",
            file.path(getwd(), "CHARLS"), file.path(getwd(), "..", "CHARLS"),
            "/data/CHARLS", "/mnt/data/CHARLS",
            path.expand("~/CHARLS"), path.expand("~/Documents/CHARLS"),
            path.expand("~/Desktop/CHARLS"), path.expand("~/Downloads/CHARLS"))
  hit <- cand[dir.exists(cand)]
  if (length(hit)) return(normalizePath(hit[1], winslash = "/"))
  stop("Cannot locate the raw CHARLS folder.\n",
       "  Set the environment variable CHARLS_RAW to the directory that contains\n",
       "  CHARLS2011/, CHARLS2013/, CHARLS2015/ ... , then re-run.\n",
       "  Windows  : setx CHARLS_RAW \"D:/data/CHARLS\"\n",
       "  Linux/mac: export CHARLS_RAW=/path/to/CHARLS",
       call. = FALSE)
}
RAW <- charls_raw()

rows <- list()
add <- function(item, path, status, detail = "") {
  rows[[length(rows) + 1]] <<- data.frame(item = item, path = path,
                                          status = status, detail = detail,
                                          stringsAsFactors = FALSE)
}

# ---- 1. required files ------------------------------------------------------
files <- c(
  "exposure_2014"   = file.path(DATA, "lh2014", "Health_History.dta"),
  "edu_2011"        = file.path(RAW, "CHARLS2011", "demographic_background.dta"),
  "psu_2013"        = file.path(DATA, "w2013", "PSU.dta"),
  "biomarker_2015"  = file.path(RAW, "CHARLS2015", "Biomarker.dta"),
  "demographic_2015"= file.path(RAW, "CHARLS2015", "Demographic_Background.dta"),
  "behaviour_2015"  = file.path(RAW, "CHARLS2015", "Health_Status_and_Functioning.dta"),
  "household_2015"  = file.path(RAW, "CHARLS2015", "Household_Income.dta"),
  "members_2015"    = file.path(RAW, "CHARLS2015", "Household_Member.dta"),
  "sample_2015"     = file.path(RAW, "CHARLS2015", "Sample_Infor.dta")
)
for (nm in names(files)) {
  ok <- file.exists(files[[nm]])
  add(paste0("file:", nm), files[[nm]], if (ok) "OK" else "MISSING",
      if (ok) paste0(round(file.size(files[[nm]]) / 1048576, 1), " MB") else "not found")
}

# ---- 2. required variables --------------------------------------------------
need <- list(
  "exposure_2014"    = c("ID", "hc023s1", "hc023s2", "hc023s3", "hc023s4", "hc023s96",
                         paste0("hc024_1_s", 1:7)),
  "edu_2011"         = c("ID", "bd001"),
  "psu_2013"         = c("communityID", "urban_nbs"),
  "biomarker_2015"   = c("ID", "communityID", "qc003", "qc004", "qc005", "qc006",
                         "qi002", "ql002", "qg002", "qg003", "qh002", "qh003",
                         "qd002", "qd003", "qe002", "qe003", "qf002"),
  "demographic_2015" = c("ID", "householdID", "ba000_w2_3", "ba004_w3_1", "be001"),
  "behaviour_2015"   = c("ID", "da049", "da059", "da061", "da067"),
  "household_2015"   = c("householdID", "ge006", "ge007", "ge008",
                         paste0("ge009_", 1:7), paste0("ge010_", 1:10)),
  "members_2015"     = c("householdID"),
  "sample_2015"      = c("ID", "died", "crosssection")
)

for (nm in names(need)) {
  f <- files[[nm]]
  if (!file.exists(f)) { add(paste0("vars:", nm), f, "SKIP", "file missing"); next }
  d <- tryCatch(read_dta(f, n_max = 0), error = function(e) NULL)
  if (is.null(d)) { add(paste0("vars:", nm), f, "ERROR", "cannot read"); next }
  miss <- setdiff(need[[nm]], names(d))
  add(paste0("vars:", nm), f, if (length(miss) == 0) "OK" else "MISSING",
      if (length(miss) == 0) paste0(length(names(d)), " vars") else paste(miss, collapse = ", "))
}

# ---- 3. software environment ------------------------------------------------
add("env:r", R.version.string, "OK", paste0("R ", R.version$major, ".", R.version$minor))

for (p in c("haven", "dplyr", "tidyr", "ggplot2")) {
  ok <- requireNamespace(p, quietly = TRUE)
  add(paste0("pkg:", p), p, if (ok) "OK" else "MISSING",
      if (ok) paste0("v", as.character(utils::packageVersion(p)))
      else paste0("install.packages(\"", p, "\")"))
}

py_cand <- c(Sys.getenv("CHARLS_PYTHON", ""), unname(Sys.which(c("python", "python3", "py"))))
py_cand <- py_cand[nzchar(py_cand) & file.exists(py_cand)]
if (!length(py_cand)) {
  add("env:python", "-", "MISSING", "python not found on PATH")
  add("pkg:pymupdf", "-", "SKIP", "needs python first")
} else {
  py <- py_cand[1]
  ver <- tryCatch(system2(py, "--version", stdout = TRUE, stderr = TRUE),
                  error = function(e) "unknown")
  add("env:python", py, "OK", trimws(paste(ver, collapse = " ")))
  st <- suppressWarnings(system2(py, c("-c", shQuote("import pymupdf")),
                                 stdout = FALSE, stderr = FALSE))
  okpy <- identical(as.integer(st), 0L)
  add("pkg:pymupdf", py, if (okpy) "OK" else "MISSING",
      if (okpy) "import pymupdf" else "pip install pymupdf")
}

# ---- 4. HTML -> PDF toolchain ----------------------------------------------
chrome <- c(Sys.getenv("CHROME_PATH", ""),
            "C:/Program Files/Google/Chrome/Application/chrome.exe",
            "C:/Program Files (x86)/Google/Chrome/Application/chrome.exe",
            "C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe",
            "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
            "/usr/bin/google-chrome", "/usr/bin/chromium", "/usr/bin/chromium-browser")
ch <- chrome[nzchar(chrome) & file.exists(chrome)]
add("tool:chrome", if (length(ch)) ch[1] else "-",
    if (length(ch)) "OK" else "MISSING", "render HTML -> PDF")

out <- do.call(rbind, rows)

# ---- 5. console report (ASCII-safe) ----------------------------------------
cat("\n=== PREPARATION CHECK ===\n")
print(out[, c("item", "status", "detail")], row.names = FALSE)
n_ok    <- sum(out$status == "OK")
n_miss  <- sum(out$status == "MISSING")
n_err   <- sum(out$status == "ERROR")
n_skip  <- sum(out$status == "SKIP")
cat("\nSummary: ", n_ok, " OK, ", n_miss, " MISSING, ",
    n_err, " ERROR, ", n_skip, " SKIPPED\n", sep = "")
write.csv(out, file.path(RES, "data_check.csv"), row.names = FALSE)
cat("Saved: ", file.path(RES, "data_check.csv"), "\n", sep = "")

# ---- 6. Chinese hand-off note (read this, do not rely on console) ----------
LBL <- c(
  "file:exposure_2014"    = "2014 生命历程 · 健康史（体力活动）",
  "file:edu_2011"         = "2011 人口学（教育）",
  "file:psu_2013"         = "2013 抽样社区（城/乡）",
  "file:biomarker_2015"   = "2015 体格检查（握力/身高/体重/步速/椅子/平衡）",
  "file:demographic_2015" = "2015 人口学（性别/出生年/婚姻）",
  "file:behaviour_2015"   = "2015 健康与功能（睡眠/吸烟/饮酒）",
  "file:household_2015"   = "2015 家庭收入（人均支出）",
  "file:members_2015"     = "2015 家庭成员（家庭规模）",
  "file:sample_2015"      = "2015 样本信息（存活状态）"
)
ST <- c(OK = "✅ 正常", MISSING = "❌ 缺失", ERROR = "❌ 读取失败", SKIP = "⏭ 已跳过")
zh <- function(x) {
  vapply(x, function(v) {
    k <- if (startsWith(v, "vars:")) sub("^vars:", "file:", v) else v
    if (k %in% names(LBL)) unname(LBL[[k]]) else v
  }, character(1), USE.NAMES = FALSE)
}
mk <- function(df) {
  if (!nrow(df)) return("_（无）_")
  c(paste0("| 检查项 | 状态 | 说明 |", "\n", "|---|---|---|"),
    sprintf("| %s | %s | %s |", zh(df$item), ST[df$status], df$detail))
}

sec_file <- out[grepl("^file:", out$item), ]
sec_var  <- out[grepl("^vars:", out$item), ]
sec_env  <- out[grepl("^(env:|pkg:)", out$item), ]
sec_tool <- out[grepl("^tool:", out$item), ]

md <- c(
  "# 准备情况检查", "",
  paste0("- 时间：", format(Sys.time(), "%Y-%m-%d %H:%M")),
  paste0("- 项目目录：`", ROOT, "`"),
  paste0("- 原始数据目录：`", RAW, "`"),
  "", paste0("**总览：", n_ok, " 项正常，", n_miss, " 项缺失，",
             n_err, " 项失败，", n_skip, " 项跳过。**"),
  "", "## 一、CHARLS 数据文件", "", mk(sec_file), "",
  "## 二、变量完整性", "", mk(sec_var), "",
  "## 三、软件环境", "", mk(sec_env), "",
  "## 四、PDF 生成工具", "", mk(sec_tool), ""
)

if (any(out$status %in% c("MISSING", "ERROR"))) {
  md <- c(md, "## 还差什么", "")
  miss_items <- out$item[out$status %in% c("MISSING", "ERROR")]
  if (any(miss_items %in% c("file:exposure_2014", "file:psu_2013"))) {
    md <- c(md, paste0(
      "- `Health_History.dta`、`PSU.dta` 在原始发布包里是压缩的，需要先解压一次：\n",
      "  `Rscript scripts/prep_data.R \"", ROOT, "\"`"))
  }
  if (any(grepl("^pkg:", miss_items))) {
    md <- c(md, paste0("- 缺 R 包：运行 `install.packages(c(",
                       paste0("\"", sub("^pkg:", "", miss_items[grepl("^pkg:(haven|dplyr|tidyr|ggplot2)", miss_items)]),
                              "\"", collapse = ", "), "))`"))
  }
  if (any(miss_items %in% c("env:python", "pkg:pymupdf"))) {
    md <- c(md, "- Python 或 PyMuPDF 缺失：`pip install pymupdf`；或用环境变量 `CHARLS_PYTHON` 指定解释器")
  }
  if (any(miss_items == "tool:chrome")) {
    md <- c(md, "- 没找到 Chrome/Edge：仅影响最后一步出 PDF，前四步不受影响。可用环境变量 `CHROME_PATH` 指定")
  }
  md <- c(md, "", "**结论：暂不能进入第 1 步，先把上面几项补齐。**")
} else {
  md <- c(md, "## 结论", "",
          "全部就绪，可以进入第 1 步（数据处理）。")
}

writeLines(md, file.path(RES, "prep_check.md"), useBytes = TRUE)
cat("Saved: ", file.path(RES, "prep_check.md"), " (Chinese, read this)\n", sep = "")

if (any(out$status %in% c("MISSING", "ERROR"))) {
  cat("\n!! Not ready. See results/prep_check.md for what is missing.\n")
  quit(status = 1)
} else {
  cat("\nAll checks passed. Ready for step 1 (data processing).\n")
}
