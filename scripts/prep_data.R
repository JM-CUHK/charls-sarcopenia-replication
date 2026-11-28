# =============================================================================
# prep_data.R  —  one-off helper: extract the two source files that the
#                 raw CHARLS release keeps inside .zip archives.
# Usage: Rscript prep_data.R [PROJECT_ROOT]
# Idempotent: anything already extracted is left untouched.
# =============================================================================

args <- commandArgs(trailingOnly = TRUE)
ROOT <- if (length(args) >= 1) args[1] else "F:/CHARLS/sarcopenia_replicate"
DATA <- file.path(ROOT, "data")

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
  stop("Cannot locate the raw CHARLS folder. Set CHARLS_RAW first ",
       "(see README, section 'Path configuration').", call. = FALSE)
}
RAW <- charls_raw()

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
