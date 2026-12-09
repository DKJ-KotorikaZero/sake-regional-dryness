# Reproduce cleaning, statistical analysis, exploratory summaries and figures.
# Terminal: Rscript 00_RUN_REPORT.R
# RStudio: source("00_RUN_REPORT.R", encoding = "UTF-8")
script_paths <- vapply(sys.frames(), function(x) {
  if (is.null(x$ofile)) "" else as.character(x$ofile)[1]
}, character(1))
script_paths <- script_paths[nzchar(script_paths)]
cli_file <- grep("^--file=", commandArgs(), value = TRUE)
if (length(script_paths)) {
  report_root <- dirname(normalizePath(tail(script_paths, 1)))
} else if (length(cli_file)) {
  report_root <- dirname(normalizePath(gsub("~+~", " ", sub("^--file=", "", cli_file[1]), fixed = TRUE)))
} else stop("Run this file with source() or Rscript.")
required <- c("jsonlite", "ggplot2")
missing <- required[!vapply(required, requireNamespace, quietly = TRUE, FUN.VALUE = logical(1))]
if (length(missing)) {
  stop("Install the missing R packages first: ", paste(missing, collapse = ", "),
       ". See the README for the installation command.")
}

# 1. Rebuild the analysis sample from the archived master table and JSON.
clean_env <- new.env(parent = globalenv())
source(file.path(report_root, "cleaning", "01_clean_sakenowa.R"),
       local = clean_env, encoding = "UTF-8")
cleaned <- read.csv(file.path(report_root, "cleaning", "output", "sake_analysis.csv"),
                    stringsAsFactors = FALSE, fileEncoding = "UTF-8")
saved <- read.csv(file.path(report_root, "data", "sake_analysis.csv"),
                  stringsAsFactors = FALSE, fileEncoding = "UTF-8")
cleaned <- cleaned[order(cleaned$brand_id), ]
saved <- saved[order(saved$brand_id), ]
stopifnot(identical(cleaned$brand_id, saved$brand_id),
          identical(cleaned$brewery_id, saved$brewery_id),
          identical(cleaned$region, saved$region))
for (nm in paste0("f", 1:6, "_latest")) {
  stopifnot(max(abs(cleaned[[nm]] - saved[[nm]])) < 1e-12)
}

# 2. Refit the regression and clustered tests; recompute all 20 CV runs.
# Fold memberships contain IDs and assignments, never precomputed predictions.
stats_env <- new.env(parent = globalenv())
source(file.path(report_root, "analysis", "01_reproduce_statistics.R"),
       local = stats_env, encoding = "UTF-8")

# 3. Post hoc prefecture summaries use the same 1,419-brand sample.
explore_env <- new.env(parent = globalenv())
source(file.path(report_root, "analysis", "03_prefecture_exploration.R"),
       local = explore_env, encoding = "UTF-8")

# 4. Draw all three report figures from the recomputed results.
figure_env <- new.env(parent = globalenv())
source(file.path(report_root, "analysis", "02_build_figures.R"),
       local = figure_env, encoding = "UTF-8")
writeLines(capture.output(sessionInfo()), file.path(report_root, "results", "sessionInfo.txt"))
cat("\nCompleted: cleaning, regression, 20 grouped CV runs, prefecture summaries and figures.\n")
cat("Summary: ", file.path(report_root, "results", "RUN_SUMMARY.txt"), "\n", sep = "")
cat("Figures: ", file.path(report_root, "figures"), "\n", sep = "")
cat("To compile the PDF separately: Rscript scripts/build_report.R\n")
