# Recreate the report figures from the recomputed numerical results.
# Run 00_RUN_REPORT.R to regenerate those results before plotting.
library(ggplot2)
library(grid)

# 自动定位本文件，可通过 00_RUN_REPORT.R、Source 或 Rscript 运行。
script_paths <- vapply(sys.frames(), function(x) {
  if (is.null(x$ofile)) "" else as.character(x$ofile)[1]
}, character(1))
script_paths <- script_paths[nzchar(script_paths)]
cli_file <- grep("^--file=", commandArgs(), value = TRUE)
if (length(script_paths)) {
  script_file <- normalizePath(tail(script_paths, 1), mustWork = TRUE)
} else if (length(cli_file)) {
  script_file <- normalizePath(gsub("~+~", " ", sub("^--file=", "", cli_file[1]), fixed = TRUE), mustWork = TRUE)
} else {
  stop("请使用 source(file.choose(), encoding = 'UTF-8') 或 Rscript 运行本文件。")
}
project_root <- dirname(dirname(script_file))
data_dir <- file.path(project_root, "data")
results_dir <- file.path(project_root, "results")
out <- file.path(project_root, "figures")
dir.create(out, recursive = TRUE, showWarnings = FALSE)
d <- read.csv(file.path(data_dir, "sake_analysis.csv"), stringsAsFactors = FALSE,
              fileEncoding = "UTF-8")
repeated <- read.csv(file.path(results_dir, "cv_20_seeds.csv"))
metrics_source <- read.csv(file.path(results_dir, "cv_metrics.csv"), stringsAsFactors = FALSE)
stopifnot(nrow(d) == 1419L, nrow(repeated) == 20L,
          all(c("Overall mean", "Region mean") %in% metrics_source$rule))
regions <- c("Hokkaido", "Tohoku", "Kanto", "Chubu", "Kinki", "Chugoku", "Shikoku", "Kyushu and Okinawa")
d$region <- factor(d$region, levels = rev(regions))
stats <- read.csv(file.path(results_dir, "region_statistics.csv"))
stats$region <- factor(stats$region, levels = rev(regions))
model <- lm(f5_latest ~ region, data = d)
resid <- residuals(model)
qq <- data.frame(theoretical = qnorm(ppoints(nrow(d))), residual = sort(resid))
slope <- diff(quantile(resid, c(.25, .75))) / diff(qnorm(c(.25, .75)))
intercept <- unname(quantile(resid, .25) - slope * qnorm(.25))

teal <- "#246576"
gold <- "#B37D30"
ink <- "#243239"
base <- theme_minimal(base_size = 10.5, base_family = "Helvetica") +
  theme(panel.grid.minor = element_blank(), panel.grid.major.y = element_blank(),
        plot.title = element_text(size = 11, face = "bold", color = ink, margin = margin(b = 8)),
        axis.title = element_text(size = 10.5, color = ink),
        axis.text = element_text(size = 9.5, color = ink),
        axis.title.x = element_text(margin = margin(t = 7)),
        axis.title.y = element_text(margin = margin(r = 7)),
        legend.position = "bottom", legend.title = element_blank(),
        legend.margin = margin(0,0,0,0), plot.margin = margin(6,6,4,6))
theme_set(base)

save_one <- function(p, stem, width = 6.5, height = 3.35) {
  ggsave(file.path(out, paste0(stem, ".pdf")), p, width = width, height = height,
         device = grDevices::pdf, useDingbats = FALSE, bg = "white")
  ggsave(file.path(out, paste0(stem, ".png")), p, width = width, height = height,
         dpi = 300, bg = "white")
}
save_pair <- function(left, right, stem, widths = c(1,1), height = 3.2) {
  draw <- function() {
    grid.newpage()
    pushViewport(viewport(layout = grid.layout(1, 2, widths = unit(widths, "null"))))
    print(left, vp = viewport(layout.pos.row = 1, layout.pos.col = 1))
    print(right, vp = viewport(layout.pos.row = 1, layout.pos.col = 2))
    popViewport()
  }
  grDevices::pdf(file.path(out, paste0(stem, ".pdf")), width = 6.5, height = height,
                 family = "Helvetica", useDingbats = FALSE)
  draw(); dev.off()
  grDevices::png(file.path(out, paste0(stem, ".png")), width = 1950,
                height = round(height * 300), res = 300, bg = "white")
  draw(); dev.off()
}

# 1. Full distributions, including valid extremes; diamonds show the mean.
p1 <- ggplot(d, aes(f5_latest, region)) +
  geom_boxplot(width = .52, orientation = "y", fill = "#E1EEF0", color = teal,
               outlier.size = .85, outlier.alpha = .5, linewidth = .45) +
  stat_summary(fun = mean, geom = "point", aes(color = "Regional mean"),
               shape = 18, size = 2.6, orientation = "y") +
  scale_color_manual(values = c("Regional mean" = gold)) +
  scale_x_continuous(breaks = seq(0, .9, .1), limits = c(0, .9),
                     expand = expansion(mult = c(.01, .01))) +
  labs(x = "Relative dryness score (f5)", y = NULL) +
  theme(legend.text = element_text(size = 9.5),
        legend.key.height = unit(.2, "cm"), legend.key.width = unit(.45, "cm"))
save_one(p1, "fig01_regional_distributions", height = 3.45)

# 2. Residual shape and unequal within-region spread.
p2a <- ggplot(qq, aes(theoretical, residual)) +
  geom_point(color = teal, alpha = .45, size = .8) +
  geom_abline(slope = slope, intercept = intercept, color = gold, linewidth = .6) +
  labs(title = "A  Normal Q-Q plot", x = "Theoretical normal quantile", y = "Residual") +
  theme(panel.grid.major.y = element_line(color = "#E7E7E7", linewidth = .25))
p2b <- ggplot(stats, aes(sd, region)) +
  geom_segment(aes(x = 0, xend = sd, yend = region), color = "#D8E5E8", linewidth = .6) +
  geom_point(color = teal, size = 2) +
  scale_x_continuous(limits = c(0, .16), breaks = c(0, .05, .1, .15),
                     labels = c("0", "0.05", "0.10", "0.15")) +
  scale_y_discrete(labels = function(x) ifelse(x == "Kyushu and Okinawa", "Kyushu and\nOkinawa", x)) +
  labs(title = "B  Within-region spread", x = "Standard deviation of f5", y = NULL) +
  theme(axis.text.y = element_text(size = 8.8), plot.margin = margin(6,5,4,1))
save_pair(p2a, p2b, "fig02_model_diagnostics", widths = c(1,1.08), height = 3.05)

# 3. Prediction uses training-only averages and original held-out brewery folds.
primary <- repeated[repeated$seed == 20261110, ]
metrics <- data.frame(rule = factor(c("Overall mean\nbaseline", "Region mean\nmodel"),
                    levels = c("Overall mean\nbaseline", "Region mean\nmodel")),
                    rmse = metrics_source$RMSE[match(c("Overall mean", "Region mean"), metrics_source$rule)])
stopifnot(abs(metrics$rmse[1] - primary$baseline_rmse) < 1e-12,
          abs(metrics$rmse[2] - primary$regional_rmse) < 1e-12)
p3a <- ggplot(metrics, aes(rule, rmse, fill = rule)) +
  geom_col(width = .54) +
  geom_text(aes(label = sprintf("%.4f", rmse)), vjust = -.65, size = 3.1, color = ink) +
  scale_fill_manual(values = c(gold, teal)) +
  scale_y_continuous(limits = c(0, .125), breaks = seq(0, .12, .03),
                     expand = expansion(mult = c(0, .01))) +
  labs(title = "A  Held-out prediction error", x = NULL, y = "RMSE") +
  theme(legend.position = "none", panel.grid.major.x = element_blank(),
        panel.grid.major.y = element_line(color = "#E7E7E7", linewidth = .25),
        axis.text.x = element_text(size = 9.5))
repeated$split <- seq_len(nrow(repeated))
p3b <- ggplot(repeated, aes(split, rmse_improvement_pct)) +
  geom_hline(yintercept = mean(repeated$rmse_improvement_pct), color = gold,
             linewidth = .5, linetype = "dashed") +
  geom_line(color = teal, linewidth = .5) +
  geom_point(color = teal, size = 1.5) +
  scale_x_continuous(breaks = c(1,5,10,15,20), limits = c(1,20)) +
  scale_y_continuous(limits = c(1.2,1.9), breaks = c(1.2,1.4,1.6,1.8),
                     labels = function(x) paste0(sprintf("%.1f", x), "%")) +
  labs(title = "B  Sensitivity to 20 splits", x = "Split number", y = "Relative RMSE reduction") +
  theme(panel.grid.major.y = element_line(color = "#E7E7E7", linewidth = .25),
        plot.margin = margin(6,6,4,4))
save_pair(p3a, p3b, "fig03_prediction_validation", widths = c(1,1), height = 3.1)
cat("Saved three report figures to", out, "\n")
