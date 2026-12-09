# Sakenowa 清酒项目：从品牌数据和固定折分配重新计算报告中的统计结果。
# 只使用 base R；不联网、不读入已经算好的预测值，也不需要 Python。
# RStudio: source(file.choose(), encoding = "UTF-8")，选择本文件。
# 命令行: Rscript analysis/01_reproduce_statistics.R

# 自动定位脚本，因此不需要把工作目录改成特定路径。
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
output_dir <- file.path(project_root, "results")
dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)
input_files <- file.path(data_dir, c("sake_analysis.csv", "cv_folds_20.csv"))
if (!all(file.exists(input_files))) {
  stop("缺少 data/sake_analysis.csv 或 data/cv_folds_20.csv；请完整解压项目。")
}
read_input <- function(name) read.csv(file.path(data_dir, name),
  stringsAsFactors = FALSE, fileEncoding = "UTF-8", check.names = FALSE)
write_table <- function(x, name) write.csv(x, file.path(output_dir, name),
  row.names = FALSE, na = "", fileEncoding = "UTF-8")
assert_close <- function(actual, expected, label, tolerance = 1e-12) {
  if (length(actual) != length(expected) || any(!is.finite(actual)) ||
      any(abs(actual - expected) > tolerance)) {
    stop("结果未通过核对：", label)
  }
}

data <- read_input("sake_analysis.csv")
folds <- read_input("cv_folds_20.csv")
region_order <- c("Hokkaido", "Tohoku", "Kanto", "Chubu", "Kinki",
                  "Chugoku", "Shikoku", "Kyushu and Okinawa")
flavor_cols <- paste0("f", 1:6, "_latest")
required_data <- c("brand_id", "brewery_id", "region", flavor_cols)
stopifnot(all(required_data %in% names(data)),
          all(c("seed", "brewery_id", "region", "fold") %in% names(folds)),
          nrow(data) == 1419L,
          length(unique(data$brewery_id)) == 975L,
          !anyDuplicated(data$brand_id),
          all(complete.cases(data[required_data])),
          all(data$region %in% region_order),
          all(data$brewery_id > 0),
          all(data$brewery_id == floor(data$brewery_id)),
          all(tapply(data$region, data$brewery_id,
                     function(x) length(unique(x))) == 1L))
Fmat <- as.matrix(data[flavor_cols])
stopifnot(is.numeric(Fmat), all(is.finite(Fmat)),
          all(Fmat >= 0 & Fmat <= 1),
          max(abs(rowSums(Fmat^2) - 1)) < 1e-8)
data$region <- relevel(factor(data$region, levels = region_order), ref = "Kanto")

# 1. 地区均值模型；Kanto 是参考组。
model <- lm(f5_latest ~ region, data = data)
null_model <- lm(f5_latest ~ 1, data = data)
classic <- anova(null_model, model)
X <- model.matrix(model)
n <- nrow(X)
k <- ncol(X)
G <- length(unique(data$brewery_id))
resid <- as.numeric(residuals(model))
bread <- solve(crossprod(X))
cluster_scores <- rowsum(X * resid, data$brewery_id)

# CR1 有限样本修正；酒造之间独立，同一酒造内允许相关和异方差。
V <- G / (G - 1) * (n - 1) / (n - k) *
  bread %*% crossprod(cluster_scores) %*% bread
contrast <- coef(model)[-1]
cluster_F <- drop(t(contrast) %*% solve(V[-1, -1], contrast)) / (k - 1)
tests <- data.frame(
  test = c("Classical partial F", "Brewery-clustered Wald F (CR1, approximate)"),
  statistic = c(classic$F[2], cluster_F),
  df1 = c(k - 1, k - 1), df2 = c(n - k, G - 1),
  p_value = c(classic$`Pr(>F)`[2],
              pf(cluster_F, k - 1, G - 1, lower.tail = FALSE)))
write_table(tests, "overall_tests.csv")

# 区间是 pointwise（逐项）近似区间，不是多重比较的同时区间。
critical_t <- qt(.975, G - 1)
coefs <- data.frame(term = names(coef(model)), estimate = as.numeric(coef(model)),
                   cluster_SE = sqrt(diag(V)), row.names = NULL)
coefs$lower <- coefs$estimate - critical_t * coefs$cluster_SE
coefs$upper <- coefs$estimate + critical_t * coefs$cluster_SE
coefs$p_value_pointwise <- 2 * pt(abs(coefs$estimate / coefs$cluster_SE),
                                 df = G - 1, lower.tail = FALSE)
write_table(coefs, "coefficients_cluster_CR1.csv")

# 每个品牌等权为主分析；每家酒造等权只作为均值敏感性分析。
region_stats <- do.call(rbind, lapply(region_order, function(r) {
  z <- data[as.character(data$region) == r, ]
  data.frame(region = r, n_brands = nrow(z),
    n_breweries = length(unique(z$brewery_id)),
    mean = mean(z$f5_latest), sd = sd(z$f5_latest))
}))
newX <- model.matrix(~ region, data.frame(region = factor(region_order,
                                                        levels = levels(data$region))))
region_stats$cluster_SE <- sqrt(diag(newX %*% V %*% t(newX)))
region_stats$lower <- region_stats$mean - critical_t * region_stats$cluster_SE
region_stats$upper <- region_stats$mean + critical_t * region_stats$cluster_SE
brewery_means <- aggregate(f5_latest ~ brewery_id + region, data, mean)
equal_weight <- aggregate(f5_latest ~ region, brewery_means, mean)
region_stats$equal_brewery_mean <- equal_weight$f5_latest[
  match(region_stats$region, as.character(equal_weight$region))]
region_stats$weight_change <- region_stats$equal_brewery_mean - region_stats$mean
write_table(region_stats, "region_statistics.csv")
write_table(brewery_means, "brewery_means.csv")
brewery_counts <- as.data.frame(table(data$brewery_id), stringsAsFactors = FALSE)
names(brewery_counts) <- c("brewery_id", "n_brands")
write_table(brewery_counts, "brands_per_brewery.csv")

model_summary <- data.frame(n_brands = n, n_breweries = G,
  mean_f5 = mean(data$f5_latest), sd_f5 = sd(data$f5_latest),
  median_f5 = median(data$f5_latest), min_f5 = min(data$f5_latest),
  max_f5 = max(data$f5_latest), R_squared = summary(model)$r.squared,
  adjusted_R_squared = summary(model)$adj.r.squared,
  SSE_full = sum(resid^2), SSE_reduced = sum((data$f5_latest - mean(data$f5_latest))^2),
  multi_brand_breweries = sum(brewery_counts$n_brands > 1),
  max_brands_per_brewery = max(brewery_counts$n_brands),
  max_equal_weight_mean_shift = max(abs(region_stats$weight_change)))
write_table(model_summary, "model_summary.csv")

# 2. 六维平方和与残差；归一化恒等式不是独立的预测模型。
normalization <- data.frame(brand_id = data$brand_id,
  squared_norm = rowSums(Fmat^2), observed_f5 = data$f5_latest,
  recovered_f5 = sqrt(pmax(0, 1 - rowSums(Fmat[, -5, drop = FALSE]^2))))
normalization$norm_error <- abs(normalization$squared_norm - 1)
normalization$reconstruction_error <- abs(normalization$observed_f5 - normalization$recovered_f5)
write_table(normalization, "normalization_check.csv")
diagnostics <- data.frame(brand_id = data$brand_id, brewery_id = data$brewery_id,
  region = data$region, observed = data$f5_latest, fitted = as.numeric(fitted(model)),
  residual = resid, standardized_residual = as.numeric(rstandard(model)),
  cooks_distance = as.numeric(cooks.distance(model)))
write_table(diagnostics, "residuals.csv")
write_table(data.frame(theoretical = qnorm(ppoints(n)), residual = sort(resid)),
            "qq_points.csv")
write_table(data.frame(component = c("Between regions", "Within regions"),
  percent = 100 * c(summary(model)$r.squared, 1 - summary(model)$r.squared)),
  "variance_explained.csv")

# 3. 使用原演讲的固定酒造折分配；同一酒造全部品牌保持在同一折。
# 所有预测均由本轮训练数据重新计算，不能使用全样本均值。
expected_seeds <- 20261110:20261129
stopifnot(!anyDuplicated(folds[c("seed", "brewery_id")]),
          all(complete.cases(folds[c("seed", "brewery_id", "region", "fold")])),
          identical(sort(unique(as.integer(folds$seed))), expected_seeds),
          all(folds$fold %in% 1:5))
cv_metrics <- vector("list", length(expected_seeds))
fold_sizes <- vector("list", length(expected_seeds))
primary_predictions <- NULL
primary_metrics <- NULL
for (i in seq_along(expected_seeds)) {
  seed <- expected_seeds[i]
  assignment <- folds[folds$seed == seed, ]
  stopifnot(nrow(assignment) == G,
            setequal(assignment$brewery_id, data$brewery_id))
  match_index <- match(data$brewery_id, assignment$brewery_id)
  stopifnot(all(as.character(data$region) == assignment$region[match_index]))
  fold <- assignment$fold[match_index]
  stopifnot(all(tapply(fold, data$brewery_id,
                      function(x) length(unique(x))) == 1L))
  pred_region <- pred_baseline <- rep(NA_real_, n)
  for (f in 1:5) {
    test <- fold == f
    train <- !test
    stopifnot(any(test), any(train),
              !any(data$brewery_id[test] %in% data$brewery_id[train]))
    train_means <- tapply(data$f5_latest[train], data$region[train], mean)
    pred_region[test] <- unname(train_means[as.character(data$region[test])])
    pred_baseline[test] <- mean(data$f5_latest[train])
  }
  stopifnot(all(is.finite(pred_region)), all(is.finite(pred_baseline)))
  rmse <- function(pred) sqrt(mean((data$f5_latest - pred)^2))
  mae <- function(pred) mean(abs(data$f5_latest - pred))
  current <- data.frame(seed = seed, baseline_rmse = rmse(pred_baseline),
    regional_rmse = rmse(pred_region), baseline_mae = mae(pred_baseline),
    regional_mae = mae(pred_region))
  current$rmse_improvement_pct <- 100 * (1 - current$regional_rmse / current$baseline_rmse)
  cv_metrics[[i]] <- current
  fold_sizes[[i]] <- data.frame(seed = seed, fold = 1:5,
    n_breweries = as.integer(table(factor(assignment$fold, levels = 1:5))),
    n_brands = as.integer(table(factor(fold, levels = 1:5))))
  if (seed == expected_seeds[1]) {
    primary_predictions <- data.frame(brand_id = data$brand_id,
      brewery_id = data$brewery_id, region = data$region, fold = fold,
      observed = data$f5_latest, pred_baseline = pred_baseline, pred_region = pred_region)
    primary_metrics <- data.frame(rule = c("Overall mean", "Region mean"),
      RMSE = c(current$baseline_rmse, current$regional_rmse),
      MAE = c(current$baseline_mae, current$regional_mae))
  }
}
cv_results <- do.call(rbind, cv_metrics)
write_table(primary_predictions, "cv_predictions_primary.csv")
write_table(primary_metrics, "cv_metrics.csv")
write_table(cv_results, "cv_20_seeds.csv")
write_table(do.call(rbind, fold_sizes), "cv_fold_sizes.csv")

# 4. 核对报告关键数值。若输入或折分配改变，则停止而不是改写结论。
assert_close(primary_metrics$RMSE,
  c(0.10837113271512994, 0.10673609031633936), "primary RMSE")
assert_close(c(min(cv_results$rmse_improvement_pct),
               mean(cv_results$rmse_improvement_pct),
               max(cv_results$rmse_improvement_pct)),
  c(1.3022212860576254, 1.515292541785594, 1.8350590292602886),
  "20-split RMSE sensitivity", tolerance = 1e-10)
assert_close(summary(model)$r.squared, 0.044777183381928265, "R squared")
assert_close(cluster_F, 9.395165468731301, "clustered Wald F", tolerance = 1e-10)
assert_close(classic$F[2], 9.448895759897788, "classical F", tolerance = 1e-10)
assert_close(max(abs(region_stats$weight_change)),
  0.00825300587278488, "equal brewery weighting")
write_table(data.frame(check = c("sample and identifiers", "flavor validity",
  "one region and one fold per brewery", "no brewery overlap in validation",
  "primary RMSE matches presentation", "all 20 split sensitivity summary",
  "classical and clustered tests", "R squared", "equal brewery weights"),
  passed = TRUE), "verification.csv")
write_table(data.frame(file = basename(input_files),
  md5 = unname(tools::md5sum(input_files))), "input_checksums.csv")
writeLines(capture.output(sessionInfo()), file.path(output_dir, "sessionInfo.txt"))
summary_lines <- c(
  "Sakenowa final report: statistics recomputed from data and frozen brewery folds",
  sprintf("Brands: %d; breweries: %d; regions: %d", n, G, k),
  sprintf("Mean f5: %.9f; SD: %.9f", mean(data$f5_latest), sd(data$f5_latest)),
  sprintf("Classical F(%d, %d) = %.9f; p = %.10g", k - 1, n - k,
          tests$statistic[1], tests$p_value[1]),
  sprintf("Approximate CR1 F(%d, %d) = %.9f; p = %.10g", k - 1, G - 1,
          tests$statistic[2], tests$p_value[2]),
  sprintf("R-squared: %.9f; adjusted R-squared: %.9f",
          summary(model)$r.squared, summary(model)$adj.r.squared),
  sprintf("Primary grouped CV RMSE: baseline %.12f; regional %.12f",
          primary_metrics$RMSE[1], primary_metrics$RMSE[2]),
  sprintf("Primary relative RMSE reduction: %.9f%%", cv_results$rmse_improvement_pct[1]),
  sprintf("20-split reduction: min %.9f%%; mean %.9f%%; max %.9f%%",
          min(cv_results$rmse_improvement_pct), mean(cv_results$rmse_improvement_pct),
          max(cv_results$rmse_improvement_pct)),
  sprintf("Largest equal-brewery mean shift: %.9f", max(abs(region_stats$weight_change))),
  "Validation losses are brand-weighted. Entire breweries are held out together.",
  "Split sensitivity is not a confidence interval. CR1 intervals are approximate and pointwise.",
  "All numerical verification checks passed.")
writeLines(summary_lines, file.path(output_dir, "RUN_SUMMARY.txt"))
cat(paste(summary_lines, collapse = "\n"), "\n")
cat("结果已保存到 results 文件夹。\n")
