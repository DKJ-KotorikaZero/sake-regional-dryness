# Sakenowa：从固定快照到可用于地区回归的数据
# 运行：解压整个文件夹后，在 R 中 source(file.choose(), encoding = "UTF-8")
# 选择本文件。也可以在 RStudio 打开本文件后点击 Source。
# 本程序不联网，不拟合模型，不修改 input 文件夹中的数据。

# 0. 检查依赖和文件位置 -----------------------------------------------------
packages <- c("jsonlite", "ggplot2")
missing_packages <- packages[!vapply(packages, requireNamespace,
                                    quietly = TRUE, FUN.VALUE = logical(1))]
if (length(missing_packages)) {
  stop("请先安装：install.packages(c(",
       paste(sprintf('"%s"', missing_packages), collapse = ", "), "))")
}

# 自动定位脚本，避免把你电脑的绝对路径写进分析代码。
script_paths <- vapply(sys.frames(), function(x) {
  if (is.null(x$ofile)) "" else as.character(x$ofile)[1]
}, character(1))
script_paths <- script_paths[nzchar(script_paths)]
cli_file <- grep("^--file=", commandArgs(), value = TRUE)
if (length(script_paths)) {
  project_dir <- dirname(normalizePath(tail(script_paths, 1)))
} else if (length(cli_file)) {
  project_dir <- dirname(normalizePath(gsub("~+~", " ", sub("^--file=", "", cli_file[1]), fixed = TRUE)))
} else {
  project_dir <- getwd()
}
input_dir <- file.path(project_dir, "input")
output_dir <- file.path(project_dir, "output")
if (!file.exists(file.path(input_dir, "sake_master.csv"))) {
  stop("请解压整个文件夹，并使用 Source 运行 01_clean_sakenowa.R。")
}
dir.create(output_dir, showWarnings = FALSE, recursive = TRUE)

# 校验输入文件：保证每次使用同一批数据，而不是当天变化的 API。
input_manifest <- read.csv(file.path(input_dir, "input_manifest.csv"),
                           stringsAsFactors = FALSE)
actual_md5 <- unname(tools::md5sum(file.path(input_dir, input_manifest$file)))
if (anyNA(actual_md5) || !identical(actual_md5, input_manifest$md5)) {
  stop("输入文件与固定快照不一致。请使用压缩包内未经修改的 input 文件夹。")
}

# 1. 读取品牌主表和官方风味 JSON -------------------------------------------
# 主表是此前已经合并过的品牌资料；本次只从中取身份、酒造和地区。
# 旧的 f1...f6、中文派生说明等不会拿来填补最新风味。
master <- read.csv(file.path(input_dir, "sake_master.csv"),
                   colClasses = "character", check.names = FALSE,
                   na.strings = c("", "NA"), fileEncoding = "UTF-8")
identity_cols <- c("brand_id", "brand_name", "brewery_id", "brewery_name",
                   "area_id", "area_name")
stopifnot(all(identity_cols %in% names(master)))
brands <- master[identity_cols]
brands$source_row <- seq_len(nrow(master))

flavor_json <- jsonlite::fromJSON(file.path(input_dir, "flavor-charts.json"))
flavors <- flavor_json[["flavorCharts"]]
stopifnot(is.data.frame(flavors),
          all(c("brandId", paste0("f", 1:6)) %in% names(flavors)))
flavors <- flavors[c("brandId", paste0("f", 1:6))]
flavor_cols <- paste0("f", 1:6, "_latest")
names(flavors) <- c("brand_id", flavor_cols)

retrieval_log <- jsonlite::fromJSON(file.path(input_dir, "retrieval_log.json"))
snapshot_utc <- retrieval_log$retrieved_at_utc[
  retrieval_log$endpoint == "flavor-charts"]
stopifnot(length(snapshot_utc) == 1L, !is.na(snapshot_utc))

# 2. 整理格式、确认主键 -----------------------------------------------------
# 只去掉文本首尾空白；空字符串记为缺失。不将缺失值变成 0。
name_cols <- c("brand_name", "brewery_name", "area_name")
text_cleanup <- data.frame(field = name_cols, whitespace_cells_changed = 0L)
for (j in seq_along(name_cols)) {
  nm <- name_cols[j]
  before <- brands[[nm]]
  after <- trimws(before, whitespace = "[\\h\\v]")
  text_cleanup$whitespace_cells_changed[j] <- sum(before != after, na.rm = TRUE)
  after[!is.na(after) & after == ""] <- NA_character_
  brands[[nm]] <- after
}

numeric_checks <- data.frame(field = character(), non_numeric_cells = integer())
for (nm in c("brand_id", "brewery_id", "area_id")) {
  original <- brands[[nm]]
  converted <- suppressWarnings(as.numeric(original))
  bad <- !is.na(original) & (is.na(converted) | !is.finite(converted))
  numeric_checks <- rbind(numeric_checks,
    data.frame(field = nm, non_numeric_cells = sum(bad)))
  if (any(bad)) stop(nm, " 含有无法解析的数值，请先核对原始记录。")
  brands[[nm]] <- converted
}
for (nm in names(flavors)) {
  original <- flavors[[nm]]
  converted <- suppressWarnings(as.numeric(original))
  bad <- !is.na(original) & is.na(converted)
  if (any(bad)) stop("官方风味字段 ", nm, " 含有无法解析的数值。")
  flavors[[nm]] <- converted
}
positive_integer <- function(x) is.finite(x) & x > 0 & x == floor(x)
stopifnot(all(positive_integer(brands$brand_id)),
          all(positive_integer(flavors$brand_id)))
duplicate_brand_ids <- sum(duplicated(brands$brand_id))
duplicate_flavor_ids <- sum(duplicated(flavors$brand_id))
if (duplicate_brand_ids || duplicate_flavor_ids) {
  stop("brand_id 不唯一。先核对重复记录，不能随意保留第一条。")
}

# 3. 按 brand_id 做左连接，保留所有品牌 -----------------------------------
# match 在这里相当于按唯一 ID 左连接；不会用相似名称猜测匹配。
match_row <- match(brands$brand_id, flavors$brand_id)
joined_data <- cbind(brands, flavors[match_row, flavor_cols, drop = FALSE])
rownames(joined_data) <- NULL
joined_data$flavor_snapshot_utc <- snapshot_utc
unmatched_flavor_ids <- flavors[!flavors$brand_id %in% brands$brand_id, ]

# 与原主表保存的 _latest 列核对，确认重建连接没有改变风味值。
stopifnot(all(flavor_cols %in% names(master)))
saved_flavor <- as.matrix(data.frame(lapply(master[flavor_cols], as.numeric)))
rebuilt_flavor <- as.matrix(joined_data[flavor_cols])
stopifnot(identical(is.na(saved_flavor), is.na(rebuilt_flavor)))
max_join_difference <- max(abs(saved_flavor - rebuilt_flavor), na.rm = TRUE)
stopifnot(max_join_difference < 1e-12)

# 4. 定义筛选条件，然后逐步筛选 -------------------------------------------
# 六轴完整便于统一制作风味画像及检查归一化；本快照不存在部分缺轴的记录。
# 若以后只研究 f5，需要重新说明是否仍要求全部六轴完整。
has_complete_flavor <- complete.cases(joined_data[flavor_cols])
f_matrix <- as.matrix(joined_data[flavor_cols])
norm_error <- abs(rowSums(f_matrix^2) - 1)
normalization_tolerance <- 1e-8
valid_flavor <- has_complete_flavor &
  rowSums(!is.finite(f_matrix)) == 0 &
  rowSums(f_matrix < 0 | f_matrix > 1, na.rm = TRUE) == 0 &
  !is.na(norm_error) & norm_error <= normalization_tolerance
is_japan <- joined_data$area_id %in% 1:47
valid_brewery_id <- positive_integer(joined_data$brewery_id)

# 可以在 RStudio 依次 View() 这些对象，展示每一步发生了什么。
after_flavor <- joined_data[has_complete_flavor, ]
after_validation <- joined_data[has_complete_flavor & valid_flavor, ]
after_japan <- joined_data[has_complete_flavor & valid_flavor & is_japan, ]
keep <- has_complete_flavor & valid_flavor & is_japan & valid_brewery_id
sake_analysis <- joined_data[keep, ]

# 没有删掉 0 分，没有按“异常高/低”删观测，没有填补风味缺失。
# 酒造名称缺失但 ID 有效的品牌保留，后续仍可按 ID 分组。
sake_analysis$missing_brewery_name <- is.na(sake_analysis$brewery_name)

# 5. 固定八大区编码 ---------------------------------------------------------
# 中部包括新潟；近畿包括三重。先定义分组，再进行模型比较。
region_order <- c("Hokkaido", "Tohoku", "Kanto", "Chubu", "Kinki",
                  "Chugoku", "Shikoku", "Kyushu and Okinawa")
region_zh <- c("北海道", "东北", "关东", "中部", "近畿", "中国地方", "四国", "九州与冲绳")
region_map <- data.frame(area_id = 1:47,
  region = rep(region_order, times = c(1, 6, 7, 9, 7, 5, 4, 8)),
  stringsAsFactors = FALSE)
region_map$region_zh <- region_zh[match(region_map$region, region_order)]
sake_analysis$region <- region_map$region[
  match(sake_analysis$area_id, region_map$area_id)]
sake_analysis$region <- relevel(factor(sake_analysis$region,
                                      levels = region_order), ref = "Kanto")
output_cols <- c("source_row", identity_cols, "region", flavor_cols,
                  "flavor_snapshot_utc", "missing_brewery_name")
sake_analysis <- sake_analysis[output_cols]
rownames(sake_analysis) <- NULL

# 6. 保存每一条记录的去留理由 -----------------------------------------------
# 理由按下列先后顺序记录；每条被排除的记录只计一次。
reason <- ifelse(!has_complete_flavor, "missing_latest_flavor",
  ifelse(!valid_flavor, "invalid_latest_flavor",
    ifelse(!is_japan, "outside_japan_prefectures",
      ifelse(!valid_brewery_id, "missing_or_invalid_brewery_id", "included"))))
reason_zh <- c(included = "纳入分析",
  missing_latest_flavor = "该次官方快照缺少完整风味",
  invalid_latest_flavor = "风味范围或归一化检查未通过",
  outside_japan_prefectures = "不属于日本47都道府县的编码",
  missing_or_invalid_brewery_id = "缺少有效酒造ID")
row_decisions <- data.frame(joined_data[c("source_row", identity_cols)],
  matched_flavor_id = !is.na(match_row), has_complete_flavor,
  valid_flavor, norm_error, is_japan, valid_brewery_id,
  included = keep, reason = reason,
  reason_zh = unname(reason_zh[reason]), stringsAsFactors = FALSE)
excluded_rows <- row_decisions[!row_decisions$included, ]

selection_flow <- data.frame(
  step = 0:5,
  stage = c("Loaded brands", "Unique brand IDs verified", "Complete current profile",
            "Valid flavor values", "Japanese prefecture", "Valid brewery ID"),
  stage_zh = c("读入品牌", "确认品牌ID唯一", "保留完整最新风味", "检查风味数值",
               "保留日本47都道府县", "确认有效酒造ID"),
  n_remaining = c(nrow(brands), nrow(joined_data), nrow(after_flavor),
                  nrow(after_validation), nrow(after_japan), nrow(sake_analysis)),
  rule = c("Fixed saved master", "Stop if keys conflict; no arbitrary deduplication",
           "All six axes from the same official snapshot are observed",
           "Finite, in [0,1], squared norm within 1e-8 of 1",
           "area_id is an integer in 1:47", "Positive integer brewery_id"),
  stringsAsFactors = FALSE)
selection_flow$n_excluded_here <- c(0L, -diff(selection_flow$n_remaining))

# 7. 缺失情况、地区覆盖率与检查结果 -----------------------------------------
check_cols <- c("brand_name", "brewery_id", "brewery_name", "area_id", flavor_cols)
missingness <- data.frame(field = check_cols,
  missing_before = vapply(joined_data[check_cols], function(x) sum(is.na(x)), integer(1)),
  n_before = nrow(joined_data),
  missing_after = vapply(sake_analysis[check_cols], function(x) sum(is.na(x)), integer(1)),
  n_after = nrow(sake_analysis), row.names = NULL)

domestic_region <- region_map$region[match(joined_data$area_id, region_map$area_id)]
region_summary <- do.call(rbind, lapply(region_order, function(r) {
  all_idx <- !is.na(domestic_region) & domestic_region == r
  kept_idx <- all_idx & keep
  data.frame(region = r, region_zh = region_zh[match(r, region_order)],
    n_master = sum(all_idx), n_complete_profile = sum(all_idx & has_complete_flavor),
    n_analysis = sum(kept_idx),
    n_breweries = length(unique(joined_data$brewery_id[kept_idx])))
}))
region_summary$profile_coverage <- region_summary$n_complete_profile / region_summary$n_master

verification <- data.frame(check = c("unique_master_brand_id", "unique_flavor_brand_id",
  "recreated_latest_values_match", "unique_final_brand_id", "complete_final_profiles",
  "valid_final_profiles", "final_prefectures_in_1_to_47", "valid_final_brewery_id",
  "row_counts_reconcile", "selection_counts_reconcile", "region_counts_reconcile",
  "one_region_per_brewery"),
  passed = c(duplicate_brand_ids == 0, duplicate_flavor_ids == 0,
    max_join_difference < 1e-12, !anyDuplicated(sake_analysis$brand_id),
    all(complete.cases(sake_analysis[flavor_cols])), all(valid_flavor[keep]),
    all(sake_analysis$area_id %in% 1:47), all(valid_brewery_id[keep]),
    nrow(joined_data) == nrow(sake_analysis) + nrow(excluded_rows),
    sum(selection_flow$n_excluded_here) == nrow(excluded_rows),
    sum(region_summary$n_analysis) == nrow(sake_analysis),
    all(tapply(as.character(sake_analysis$region), sake_analysis$brewery_id,
               function(x) length(unique(x))) == 1)))
stopifnot(all(verification$passed))

# 主分析只用 region 作 X；其他风味轴可展示，但不能用来预测 f5。
data_dictionary <- data.frame(field = output_cols,
  meaning = c("原主表的数据行号（不含表头）", "品牌ID；分析主键", "品牌名称",
    "酒造ID；聚类和验证分组", "酒造名称；允许缺失", "都道府县ID", "都道府县名称",
    "八大区；主解释变量，参考组Kanto", "芳香显著", "醇厚丰富", "厚重饱满",
    "柔和内敛", "相对干爽；主响应Y", "轻盈清爽", "风味快照获取时间（UTC）",
    "酒造名称是否缺失"), stringsAsFactors = FALSE)

# 8. 导出：原始输入不变，生成文件集中放在 output ----------------------------
save_csv <- function(x, filename) {
  write.csv(x, file.path(output_dir, filename), row.names = FALSE,
            na = "", fileEncoding = "UTF-8")
}
save_csv(sake_analysis, "sake_analysis.csv")
saveRDS(sake_analysis, file.path(output_dir, "sake_analysis.rds"), version = 3)
save_csv(selection_flow, "selection_flow.csv")
save_csv(row_decisions, "row_decisions.csv")
save_csv(excluded_rows, "excluded_rows.csv")
save_csv(missingness, "missingness_before_after.csv")
save_csv(region_summary, "region_summary.csv")
save_csv(region_map, "region_map.csv")
save_csv(data_dictionary, "data_dictionary.csv")
save_csv(text_cleanup, "text_cleanup.csv")
save_csv(numeric_checks, "numeric_checks.csv")
save_csv(unmatched_flavor_ids, "unmatched_flavor_ids.csv")
save_csv(verification, "verification.csv")
writeLines(capture.output(sessionInfo()), file.path(output_dir, "sessionInfo.txt"))

# 自动生成汇报图和可打开的 HTML 报告；展示逻辑在 helpers 中。
source(file.path(project_dir, "helpers", "make_report.R"), local = TRUE, encoding = "UTF-8")
make_cleaning_report()

print(selection_flow[c("step", "stage_zh", "n_remaining", "n_excluded_here")],
      row.names = FALSE)
cat("\n最终品牌数：", nrow(sake_analysis),
    "\n最终酒造数：", length(unique(sake_analysis$brewery_id)),
    "\n保留的酒造名称缺失记录：", sum(sake_analysis$missing_brewery_name),
    "\n保留的 f5=0 记录：", sum(sake_analysis$f5_latest == 0),
    "\n所有检查通过。结果目录：", output_dir, "\n", sep = "")
