# 只负责呈现已经计算好的清洗结果，不改变任何筛选条件。
make_cleaning_report <- function() {
  library(ggplot2)
  navy <- "#17354A"
  teal <- "#177E89"
  theme_set(theme_minimal(base_size = 12) +
    theme(plot.title = element_text(face = "bold", color = navy, size = 18),
          plot.subtitle = element_text(color = "#475569", margin = margin(b = 14)),
          panel.grid.minor = element_blank(), panel.grid.major.y = element_blank(),
          axis.title.y = element_blank(), plot.margin = margin(18, 24, 18, 18),
          plot.caption = element_text(color = "#64748B", hjust = 0)))

  stages <- selection_flow
  stages$stage <- factor(stages$stage, levels = rev(stages$stage))
  stages$label <- paste0(format(stages$n_remaining, big.mark = ",", trim = TRUE),
    ifelse(stages$n_excluded_here > 0,
           paste0("   (-", format(stages$n_excluded_here, big.mark = ",", trim = TRUE), ")"), ""))
  plot_flow <- ggplot(stages, aes(x = n_remaining, y = stage)) +
    geom_col(fill = teal, width = .58) +
    geom_text(aes(label = label), hjust = -0.08, size = 3.8, color = navy) +
    scale_x_continuous(limits = c(0, max(stages$n_remaining) * 1.28),
                       breaks = seq(0, 3000, 1000)) +
    labs(title = "How the analysis sample was selected",
      subtitle = paste0("Fixed Sakenowa snapshot | ", substr(snapshot_utc, 1, 10), " UTC"),
      x = "Number of brands remaining",
      caption = "Zeros were retained. Missing profiles were not imputed.\nData: sakenowa.com")

  regions <- region_summary
  regions$region <- factor(regions$region, levels = rev(region_order))
  regions$label <- sprintf("%.1f%%  (%d / %d)", regions$profile_coverage * 100,
                           regions$n_complete_profile, regions$n_master)
  plot_coverage <- ggplot(regions, aes(x = profile_coverage, y = region)) +
    geom_col(fill = navy, width = .58) +
    geom_text(aes(label = label), hjust = -0.08, size = 3.8, color = navy) +
    scale_x_continuous(limits = c(0, 1.10), breaks = seq(0, 1, .25),
                       labels = function(x) paste0(round(x * 100), "%")) +
    labs(title = "Flavor-profile coverage differs by region",
      subtitle = "Denominator: all brands assigned to that region in the saved master",
      x = "Share with a complete current flavor profile",
      caption = "Coverage describes data availability; it is not a flavor score.\nData: sakenowa.com")

  save_png <- function(plot, name, height) {
    path <- file.path(output_dir, name)
    if (requireNamespace("ragg", quietly = TRUE)) {
      ggsave(path, plot = plot, width = 11, height = height, dpi = 180,
             device = ragg::agg_png, bg = "white")
    } else {
      ggsave(path, plot = plot, width = 11, height = height, dpi = 180, bg = "white")
    }
  }
  save_png(plot_flow, "01_sample_selection.png", 6.2)
  save_png(plot_coverage, "02_region_coverage.png", 6.5)

  esc <- function(x) {
    x <- as.character(x); x[is.na(x)] <- ""
    x <- gsub("&", "&amp;", x, fixed = TRUE)
    x <- gsub("<", "&lt;", x, fixed = TRUE)
    gsub(">", "&gt;", x, fixed = TRUE)
  }
  html_table <- function(d) {
    header <- paste0("<th>", esc(names(d)), "</th>", collapse = "")
    rows <- apply(d, 1, function(r) paste0("<tr><td>",
      paste(esc(r), collapse = "</td><td>"), "</td></tr>"))
    paste0("<table><thead><tr>", header, "</tr></thead><tbody>",
           paste(rows, collapse = ""), "</tbody></table>")
  }
  flow_display <- selection_flow[c("stage_zh", "n_remaining", "n_excluded_here")]
  names(flow_display) <- c("步骤", "剩余品牌", "本步排除")
  miss_display <- missingness[c("field", "missing_before", "missing_after")]
  names(miss_display) <- c("字段", "筛选前缺失数", "筛选后缺失数")
  region_display <- region_summary[c("region_zh", "n_master", "n_analysis", "n_breweries")]
  names(region_display) <- c("地区", "主表品牌数", "分析品牌数", "分析酒造数")
  n <- nrow(sake_analysis)
  n_missing <- sum(reason == "missing_latest_flavor")
  n_other <- sum(reason == "outside_japan_prefectures")
  n_breweries <- length(unique(sake_analysis$brewery_id))
  zeros <- sum(sake_analysis$f5_latest == 0)
  unknown_names <- sum(sake_analysis$missing_brewery_name)

  slide_text <- paste0(
    "I started with ", format(nrow(brands), big.mark = ",", trim = TRUE),
    " brand records and joined the saved official flavor snapshot by brand ID. ",
    "I excluded ", format(n_missing, big.mark = ",", trim = TRUE),
    " brands without a complete current flavor profile and ", n_other,
    " brands not assigned to one of Japan's 47 prefectures. ",
    "All remaining profiles passed the numeric and normalization checks. ",
    "The analysis sample contains ", format(n, big.mark = ",", trim = TRUE),
    " brands from ", n_breweries,
    " breweries. Missing flavor scores were not imputed, and observed zeros were retained.")
  writeLines(slide_text, file.path(output_dir, "presentation_notes_en.txt"), useBytes = TRUE)

  html <- paste0('<!doctype html><html lang="zh-CN"><meta charset="utf-8">',
    '<meta name="viewport" content="width=device-width,initial-scale=1">',
    '<title>Sakenowa 数据筛选记录</title><style>',
    'body{margin:0;background:#f3f5f7;color:#233648;font:16px/1.7 -apple-system,BlinkMacSystemFont,"Segoe UI",sans-serif}',
    'main{max-width:1040px;margin:32px auto;padding:40px 48px;background:white;border-radius:14px}',
    'h1{font-size:32px;line-height:1.25;margin:6px 0 12px;color:#17354a}',
    'h2{font-size:22px;margin:36px 0 12px;color:#17354a}.meta{color:#617182;font-size:14px}',
    '.lead{font-size:20px}.note{padding:16px 20px;background:#eef6f7;border-left:4px solid #177e89}',
    'table{border-collapse:collapse;width:100%;font-size:14px;margin:18px 0}',
    'th{text-align:left;background:#17354a;color:white;padding:10px 12px}',
    'td{padding:9px 12px;border-bottom:1px solid #e3e9ee}tr:nth-child(even){background:#f8fafb}',
    'img{display:block;max-width:100%;height:auto;margin:22px 0}',
    'code{background:#f0f3f5;padding:2px 5px;border-radius:4px;overflow-wrap:anywhere}',
    'a{color:#116b80}li{margin:7px 0}.foot{color:#617182;font-size:13px;margin-top:32px}',
    '@media(max-width:700px){main{margin:0;padding:24px 18px;border-radius:0}h1{font-size:27px}table{font-size:12px}}',
    '@media print{body{background:white}main{margin:0;padding:0;max-width:none}img,table{break-inside:avoid}}',
    '</style><main><div class="meta">Sakenowa · 固定数据快照 · 清洗与筛选</div>',
    '<h1>从品牌主表到地区回归样本</h1>',
    '<p class="lead">', nrow(brands), ' 个品牌 → ', n,
    ' 个分析品牌，来自 ', n_breweries, ' 个酒造。</p>',
    '<p class="meta">风味快照：', esc(snapshot_utc),
    '。一行代表一个品牌，而非一款具体产品、一个批次或一条评论。</p>',
    '<h2>1. 输入与重建方式</h2>',
    '<p>输入包括此前已经合并的品牌主表、该次官方风味 JSON 和获取日志。',
    '程序从主表仅提取品牌、酒造及地区信息，重新按唯一 <code>brand_id</code>',
    ' 左连接官方风味快照。它重现的是“现有固定数据到分析样本”的过程，不包含最早的品牌资料采集。</p>',
    '<p>输入文件通过 MD5 校验；重建的六维结果与主表保存的 <code>_latest</code>',
    ' 列核对一致。程序运行时不联网，也不混入旧日期的风味值。</p>',
    '<h2>2. 样本筛选</h2>', html_table(flow_display),
    '<img src="01_sample_selection.png" alt="各筛选步骤剩余样本量">',
    '<p>风味值必须有限且位于 [0,1]，六轴平方和与 1 的差不超过 10⁻⁸。',
    '这项检查基于当前数据的归一化结构，不代表对真实风味进行了外部验证。</p>',
    '<p>完整六维用于统一风味画像及结构检查。本次快照中不存在仅部分轴缺失的记录，',
    '因此该规则与仅要求 f5 不缺失得到相同的风味覆盖数量。</p>',
    '<div class="note"><strong>如实保留的情况：</strong>品牌 ID 重复 ', duplicate_brand_ids,
    ' 条；f5 为 0 的观测保留 ', zeros, ' 条；酒造名称缺失但 ID 有效的观测保留 ',
    unknown_names, ' 条。没有插补、截尾、重新归一化或按模型结果删点。</div>',
    '<h2>3. 缺失与地区覆盖</h2>', html_table(miss_display),
    '<p>表中“筛选后缺失减少”来自明确的样本限制，并不意味着补齐了缺失信息。</p>',
    '<img src="02_region_coverage.png" alt="各地区完整风味覆盖率">',
    html_table(region_display),
    '<p>地区覆盖率的分母是主表中该地区的全部品牌。覆盖率不同提示可用样本可能具有选择性；',
    '它不能证明缺失机制随机，也不能用于推断一个地区的风味高低。</p>',
    '<h2>4. 分析字段与边界</h2>', html_table(data_dictionary),
    '<ul><li>主响应为 f5_latest，主解释变量为 region；关东 Kanto 是参考组。</li>',
    '<li>地区编码固定为八大区，中部包含新潟，近畿包含三重。</li>',
    '<li>品牌 ID 是主键；酒造 ID 用于后续聚类推断和分组验证。</li>',
    '<li>其余五个风味轴不用于预测 f5，因为六维存在平方和约为 1 的约束。</li>',
    '<li>历史风味、由风味生成的标签和中文说明没有进入分析数据。评论完整性不是本次纳入条件。</li>',
    '<li>本报告只完成数据准备，不包含回归系数、显著性检验或预测准确率。</li></ul>',
    '<h2>5. 汇报时可以这样说明</h2><p class="note">', esc(slide_text), '</p>',
    '<h2>6. 可追溯文件</h2>',
    '<p><code>sake_analysis.csv / .rds</code> 是最终数据；',
    '<code>selection_flow.csv</code> 是筛选计数；<code>row_decisions.csv</code>',
    ' 逐行记录去留；<code>excluded_rows.csv</code> 保留全部排除记录。',
    '<code>verification.csv</code> 中的 ', nrow(verification), ' 项检查全部通过。</p>',
    '<p class="foot">数据归属：<a href="https://sakenowa.com">さけのわデータ</a>。',
    '<a href="https://muro.sakenowa.com/sakenowa-data/">官方字段说明</a>。',
    '中文解释和筛选规则为本项目整理。</p></main></html>')
  writeLines(html, file.path(output_dir, "cleaning_report.html"), useBytes = TRUE)
}
