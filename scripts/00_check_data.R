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
            "/data/CHARLS", path.expand("~/CHARLS"))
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

# ---- 3. PDF toolchain -------------------------------------------------------
chrome <- c("C:/Program Files/Google/Chrome/Application/chrome.exe",
            "C:/Program Files (x86)/Google/Chrome/Application/chrome.exe")
ch <- chrome[file.exists(chrome)]
add("tool:chrome", if (length(ch)) ch[1] else "-",
    if (length(ch)) "OK" else "MISSING", "used for HTML -> PDF")

out <- do.call(rbind, rows)
cat("\n=== DATA CHECK ===\n")
print(out[, c("item", "status", "detail")], row.names = FALSE)
cat("\nSummary: ", sum(out$status == "OK"), " OK, ",
    sum(out$status == "MISSING"), " MISSING, ",
    sum(out$status == "ERROR"), " ERROR\n", sep = "")

write.csv(out, file.path(RES, "data_check.csv"), row.names = FALSE)
cat("Saved: ", file.path(RES, "data_check.csv"), "\n", sep = "")
if (any(out$status %in% c("MISSING", "ERROR"))) {
  cat("\n!! Pipeline cannot run until MISSING items are resolved.\n")
  miss_items <- out$item[out$status %in% c("MISSING", "ERROR")]
  if (any(miss_items %in% c("file:exposure_2014", "file:psu_2013"))) {
    cat("\n  Health_History.dta and PSU.dta live inside .zip archives in the raw\n",
        "  release and must be extracted into <PROJECT_ROOT>/data/ first.\n",
        "  Run this once:\n\n",
        "      Rscript scripts/prep_data.R \"", ROOT, "\"\n\n",
        "  It unpacks:\n",
        "      ", RAW, "/2014 CHARLS Life History Survey/Health_History.zip -> data/lh2014/\n",
        "      ", RAW, "/CHARLS2013_Dataset.zip -> data/w2013/  (PSU + Demographic_Background)\n",
        sep = "")
  }
  quit(status = 1)
} else {
  cat("\nAll required data present. Ready for step 1.\n")
}
