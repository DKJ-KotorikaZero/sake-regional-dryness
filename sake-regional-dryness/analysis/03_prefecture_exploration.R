# 看到八大区结果后追加的描述性探索：四国与关东的县级均值。
# 每个品牌等权，沿用主分析的 1,419 个品牌；不重新选择样本或折分配。
# 命令行：Rscript analysis/03_prefecture_exploration.R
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
output_dir <- file.path(project_root, "results")
dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)
data <- read.csv(file.path(project_root, "data", "sake_analysis.csv"),
                 stringsAsFactors = FALSE, fileEncoding = "UTF-8")
required <- c("brand_id", "brewery_id", "area_id", "area_name", "region", "f5_latest")
stopifnot(all(required %in% names(data)), nrow(data) == 1419L,
          !anyDuplicated(data$brand_id), all(complete.cases(data[required])),
          all(is.finite(data$f5_latest)),
          all(tapply(data$area_id, data$brewery_id,
                     function(x) length(unique(x))) == 1L))
prefecture_names <- c(`8` = "Ibaraki", `9` = "Tochigi", `10` = "Gunma",
  `11` = "Saitama", `12` = "Chiba", `13` = "Tokyo", `14` = "Kanagawa",
  `36` = "Tokushima", `37` = "Kagawa", `38` = "Ehime", `39` = "Kochi")
region_codes <- list(Shikoku = 36:39, Kanto = 8:14)
summaries <- lapply(names(region_codes), function(r) {
  z <- data[data$region == r, ]
  stopifnot(setequal(unique(z$area_id), region_codes[[r]]),
            all(data$region[data$area_id %in% region_codes[[r]]] == r))
  region_mean <- mean(z$f5_latest)
  do.call(rbind, lapply(region_codes[[r]], function(id) {
    p <- z[z$area_id == id, ]
    remainder <- z[z$area_id != id, ]
    data.frame(region = r, area_id = id,
      area_name = p$area_name[1], prefecture = unname(prefecture_names[as.character(id)]),
      n_brands = nrow(p), n_breweries = length(unique(p$brewery_id)),
      mean_f5 = mean(p$f5_latest), sd_f5 = sd(p$f5_latest),
      share_of_region_brands = nrow(p) / nrow(z),
      region_n_brands = nrow(z), region_mean_f5 = region_mean,
      other_n_brands = nrow(remainder),
      mean_excluding_prefecture = mean(remainder$f5_latest),
      change_when_excluded = mean(remainder$f5_latest) - region_mean)
  }))
})
prefecture_summary <- do.call(rbind, summaries)
write.csv(prefecture_summary, file.path(output_dir, "prefecture_exploration.csv"),
          row.names = FALSE, fileEncoding = "UTF-8")
kochi <- prefecture_summary[prefecture_summary$area_id == 39, ]
kanto <- prefecture_summary[prefecture_summary$region == "Kanto", ]
tochigi <- kanto[kanto$area_id == 9, ]
lines <- c(
  "Exploratory descriptive check conducted after inspecting the regional results.",
  "Same 1,419-brand analysis sample; brands receive equal weight.",
  sprintf("Kochi: %d of %d Shikoku brands; mean f5 = %.6f.",
          kochi$n_brands, kochi$region_n_brands, kochi$mean_f5),
  sprintf("Shikoku mean: %.6f including Kochi; %.6f for the remaining %d brands.",
          kochi$region_mean_f5, kochi$mean_excluding_prefecture, kochi$other_n_brands),
  sprintf("Kanto prefecture means: %.6f to %.6f; overall brand mean: %.6f.",
          min(kanto$mean_f5), max(kanto$mean_f5), mean(data$f5_latest)),
  sprintf("Kanto mean: %.6f; excluding Tochigi (%d brands): %.6f.",
          tochigi$region_mean_f5, tochigi$n_brands, tochigi$mean_excluding_prefecture),
  sprintf("Kanto means after excluding any one prefecture: %.6f to %.6f.",
          min(kanto$mean_excluding_prefecture), max(kanto$mean_excluding_prefecture)))
writeLines(lines, file.path(output_dir, "prefecture_exploration_summary.txt"))
cat(paste(lines, collapse = "\n"), "\n")
