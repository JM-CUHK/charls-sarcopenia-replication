# =============================================================================
# prep_data.R  —  one-off helper: extract the two source files that the
#                 raw CHARLS release keeps inside .zip archives.
# Usage: Rscript prep_data.R [PROJECT_ROOT]
# Idempotent: anything already extracted is left untouched.
# =============================================================================

args <- commandArgs(trailingOnly = TRUE)
ROOT <- if (length(args) >= 1) args[1] else getwd()
DATA <- file.path(ROOT, "data")

charls_raw <- function() {
  # A folder "looks like" the CHARLS release when it directly contains at least
  # one of the wave folders. A candidate that merely exists (e.g. a parent
  # directory holding the real data in a subfolder) is skipped -- otherwise the
  # first existing path wins and every file is then reported as missing with no
  # explanation of why.
  looks_like <- function(p) {
    subs <- c("CHARLS2011", "CHARLS2013", "CHARLS2013_Dataset",
              "CHARLS2013_Dataset.zip", "CHARLS2015",
              "2014 CHARLS Life History Survey")
    any(file.exists(file.path(p, subs)))
  }
  p <- Sys.getenv("CHARLS_RAW", unset = "")
  if (nzchar(p)) {
    if (!dir.exists(p)) return("")
    return(normalizePath(p, winslash = "/"))   # explicit setting: trust it
  }
  base <- c("F:/CHARLS", "C:/CHARLS", "D:/CHARLS", "E:/CHARLS",
            "/data/CHARLS", "/mnt/data/CHARLS",
            path.expand("~/CHARLS"), path.expand("~/Documents/CHARLS"),
            path.expand("~/Desktop/CHARLS"), path.expand("~/Downloads/CHARLS"),
            path.expand("~/Downloads/CHARLS数据"), path.expand("~/数据/CHARLS"),
            file.path(getwd(), "CHARLS"), file.path(getwd(), "..", "CHARLS"))
  cand <- c(base, file.path(base, "test"), file.path(base, "data"),
            file.path(base, "raw"), file.path(base, "原始数据"))
  cand <- cand[dir.exists(cand)]
  hit  <- cand[vapply(cand, looks_like, logical(1))]
  if (length(hit)) return(normalizePath(hit[1], winslash = "/"))
  ""    # not found
}
RAW <- charls_raw()
if (!nzchar(RAW)) {
  stop("Cannot locate the raw CHARLS folder.\n",
       "  Point the CHARLS_RAW environment variable at the directory that directly\n",
       "  contains CHARLS2011/ CHARLS2013_Dataset.zip CHARLS2015/ etc., then re-run.\n",
       "  Windows  : setx CHARLS_RAW \"D:/data/CHARLS\"\n",
       "  Linux/mac: export CHARLS_RAW=/path/to/CHARLS",
       call. = FALSE)
}
dir.create(file.path(DATA, "lh2014"), recursive = TRUE, showWarnings = FALSE)
dir.create(file.path(DATA, "w2013"),  recursive = TRUE, showWarnings = FALSE)

step <- function(label, zip, members, dest) {
  tgt <- file.path(dest, members)
  if (all(file.exists(tgt))) {
    cat(sprintf("  [skip] %-24s already present\n", label)); return(invisible(NULL))
  }
  if (!file.exists(zip)) {
    cat(sprintf("  [FAIL] %-24s archive not found: %s\n", label, zip)); return(invisible(NULL))
  }
  utils::unzip(zip, files = members, exdir = dest, junkpaths = TRUE)
  ok <- all(file.exists(tgt))
  cat(sprintf("  [%s] %-24s -> %s\n", if (ok) " OK " else "FAIL", label, dest))
}

cat("=== prep_data ===\n")
cat("  RAW  =", RAW,  "\n  DATA =", DATA, "\n\n")

# 2014 Life History Survey -> exposure
step("Health_History.dta",
     file.path(RAW, "2014 CHARLS Life History Survey", "Health_History.zip"),
     "Health_History.dta",
     file.path(DATA, "lh2014"))

# 2013 wave -> sampling frame (PSU) + education fallback
z13 <- file.path(RAW, "CHARLS2013_Dataset.zip")
step("PSU.dta", z13, "PSU.dta", file.path(DATA, "w2013"))
step("Demographic_Background.dta", z13, "Demographic_Background.dta", file.path(DATA, "w2013"))

cat("\nDone. Re-run 00_check_data.R to confirm.\n")
