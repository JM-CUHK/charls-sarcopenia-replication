# =============================================================================
# 03b_flow_chart.R  —  STEP 3b  Supplementary Fig. S1 (participant flow chart)
#
# Draws the CONSORT-style flow diagram the original article ships as its first
# supplementary PDF: a vertical chain of boxes with the number excluded at each
# step hanging off to the right.
#
# Inputs : results/cohort_flow.csv
# Outputs: results/figS1_flow.png / .tif  (180 mm wide, 600 dpi)
# Usage  : Rscript 03b_flow_chart.R [PROJECT_ROOT]
# =============================================================================

suppressPackageStartupMessages({ library(ggplot2); library(dplyr) })

args <- commandArgs(trailingOnly = TRUE)
ROOT <- if (length(args) >= 1) args[1] else getwd()
RES  <- file.path(ROOT, "results")
dir.create(RES, recursive = TRUE, showWarnings = FALSE)

flow <- read.csv(file.path(RES, "cohort_flow.csv"), stringsAsFactors = FALSE)
stopifnot(nrow(flow) == 6)

n <- flow$n
comma <- function(x) formatC(x, format = "d", big.mark = ",")
# exclusions: everyone lost between two consecutive steps
dropped <- c(NA, head(n, -1) - n[-1])
drop_lab <- c(
  NA,
  "Died before the 2015 wave",
  "Without a physical examination",
  "Aged <60 years",
  "Missing sarcopenia components",
  "Missing demographic data"
)

box_lab <- c(
  sprintf("Participants who completed both the\n2014 life history and 2015 surveys\n(n = %s)", comma(n[1])),
  sprintf("Alive in 2015\n(n = %s)", comma(n[2])),
  sprintf("With a physical examination\n(n = %s)", comma(n[3])),
  sprintf("Aged \u2265 60 years\n(n = %s)", comma(n[4])),
  sprintf("With complete sarcopenia data\n(n = %s)", comma(n[5])),
  sprintf("Analytic sample, complete covariates\n(n = %s)", comma(n[6]))
)

k       <- length(n)
h       <- 0.105                     # box height (y units)
gap     <- 0.052                     # vertical gap between boxes
top     <- 0.985
y_top   <- top - (0:(k - 1)) * (h + gap)
y_bot   <- y_top - h
y_mid   <- (y_top + y_bot) / 2
# each exclusion is taken out of the connector between two boxes, so the
# side box is centred on the gap, not on the box below it
y_gap   <- (y_bot[-k] + y_top[-1]) / 2

CX      <- 0.34                      # centre of the main chain
BW      <- 0.40                      # main box width
EX      <- 0.845                     # centre of the exclusion boxes
EW      <- 0.29                      # exclusion box width

main_df <- data.frame(xmin = CX - BW / 2, xmax = CX + BW / 2,
                      ymin = y_bot, ymax = y_top, lab = box_lab)
drop_df <- data.frame(xmin = EX - EW / 2, xmax = EX + EW / 2,
                      ymin = y_gap - h * 0.36, ymax = y_gap + h * 0.36,
                      lab = sprintf("%s\n(n = %s)", drop_lab[-1], comma(dropped[-1])))

# vertical connectors between consecutive main boxes
vlines <- data.frame(x = CX, xend = CX,
                     y = y_bot[-k] - 0.004, yend = y_top[-1] + 0.012)

# horizontal connectors from each gap to its exclusion box
hlines <- data.frame(x = CX, xend = EX - EW / 2 - 0.012,
                     y = y_gap, yend = y_gap)

p <- ggplot() +
  geom_rect(data = main_df, aes(xmin = xmin, xmax = xmax, ymin = ymin, ymax = ymax),
            fill = "white", colour = "black", linewidth = 0.45) +
  geom_rect(data = drop_df, aes(xmin = xmin, xmax = xmax, ymin = ymin, ymax = ymax),
            fill = "grey96", colour = "black", linewidth = 0.35) +
  geom_segment(data = vlines, aes(x = x, xend = xend, y = y, yend = yend),
               linewidth = 0.4,
               arrow = arrow(length = unit(1.5, "mm"), type = "closed")) +
  geom_segment(data = hlines, aes(x = x, xend = xend, y = y, yend = yend),
               linewidth = 0.35, linetype = "solid",
               arrow = arrow(length = unit(1.3, "mm"), type = "closed")) +
  geom_text(data = main_df, aes(x = (xmin + xmax) / 2, y = (ymin + ymax) / 2, label = lab),
            family = "serif", size = 2.85, lineheight = 0.95) +
  geom_text(data = drop_df, aes(x = (xmin + xmax) / 2, y = (ymin + ymax) / 2, label = lab),
            family = "serif", size = 2.6, lineheight = 0.95) +
  coord_cartesian(xlim = c(0.06, 0.99), ylim = c(0.012, 1.0), expand = FALSE) +
  theme_void() +
  theme(plot.margin = margin(2, 2, 2, 2))

W <- 180 / 25.4                       # 180 mm, the printed text width
H <- W * 0.60

ggsave(file.path(RES, "figS1_flow.png"), p, width = W, height = H, dpi = 600, bg = "white")
ggsave(file.path(RES, "figS1_flow.tif"), p, width = W, height = H, dpi = 600,
       bg = "white", compression = "lzw")

cat(sprintf("Saved: figS1_flow.png / .tif  (%.1f x %.1f mm)\n", W * 25.4, H * 25.4))
cat(sprintf("  chain: %s\n", paste(format(n, big.mark = ","), collapse = " -> ")))
cat(sprintf("  excluded: %s\n", paste(format(dropped[-1], big.mark = ","), collapse = ", ")))
