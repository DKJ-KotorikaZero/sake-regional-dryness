# Methods and result files

This project asks whether eight broad Japanese regions explain variation in Sakenowa brand-level dryness and improve predictions for brands from held-out breweries. The response is `f5_latest`; region is the only predictor. See the [data dictionary](DATA_DICTIONARY.md) for fields and region codes.

## Sample construction

[`cleaning/01_clean_sakenowa.R`](../cleaning/01_clean_sakenowa.R) checks input hashes and unique IDs, trims name fields, and joins the saved flavor-chart JSON to the master by `brand_id`. The included master is a 12-column subset of the previously merged archival table; its 3,306 rows, row order, and retained values are preserved.

| Sequential step | Brands retained | Removed at step |
|---|---:|---:|
| Master with unique brand IDs | 3,306 | 0 |
| All six snapshot coordinates observed | 1,421 | 1,885 |
| Finite values in [0, 1]; squared norm within 10⁻⁸ of 1 | 1,421 | 0 |
| Japanese prefecture code, 1–47 | 1,419 | 2 |
| Positive integer brewery ID | 1,419 | 0 |

The two geographic exclusions have code 0, “Other.” Zero scores are retained, and missing flavor values are not imputed. The resulting sample contains 975 breweries. Complete-profile coverage is 1,421/3,306 = 43.0%; the final domestic sample has 1,419 observations. Cleaning writes row-level decisions, selection counts, and verification outputs to `cleaning/output/`.

## Regional means and inference

[`analysis/01_reproduce_statistics.R`](../analysis/01_reproduce_statistics.R) fits `lm(f5_latest ~ region)` with Kanto as the reference. The intercept is the Kanto mean; the seven coefficients are differences from that mean. Fitted values equal regional sample means, with each brand receiving equal weight. This is the one-way ANOVA model.

The classical comparison with an intercept-only model uses F(7, 1411). The main inference uses a brewery-clustered CR1 covariance estimate because brands from one brewery may be dependent. With n = 1,419, k = 8, G = 975, and B = (XᵀX)⁻¹, the implemented estimate is:

$$
\widehat V_{\mathrm{CR1}}=
\frac{G}{G-1}\frac{n-1}{n-k}
B\left(\sum_g X_g^\top\widehat\varepsilon_g
\widehat\varepsilon_g^\top X_g\right)B.
$$

The joint Wald statistic divides the seven-contrast quadratic form by 7 and uses an approximate F(7, 974) reference distribution. Individual 95% intervals use t₉₇₄ and are pointwise, without a multiple-comparison adjustment. This approach permits unequal variances and within-brewery dependence while assuming independence across breweries.

Diagnostics compare residual Q–Q points and regional standard deviations. A separate sensitivity calculation first averages within each brewery, then averages those brewery means within each region. The largest change from brand weighting is about 0.0083 in Hokkaido.

The six flavor coordinates satisfy a unit-norm identity to numerical precision. The remaining five coordinates almost exactly reconstruct `f5_latest`, so they are excluded as predictors. The analysis concerns relative dryness scores and regional associations, not causal effects or bottle-level sensory measurements.

## Validation

The script reads 20 saved, region-stratified five-fold assignments from `data/cv_folds_20.csv`. Every brewery's brands stay together, and each fold has 195 breweries. Region counts across folds differ by at most one brewery. The primary split is 20261110.

For each held-out fold, training observations supply (1) one overall mean and (2) a mean for each region. Both rules predict the same held-out brands. RMSE and MAE pool all held-out brand errors, giving brands equal weight. Relative RMSE reduction is `100 × (1 − regional_RMSE / baseline_RMSE)`.

Primary RMSE decreases from 0.108371 to 0.106736, a 1.5% reduction. Across 20 assignments, reductions range from 1.3% to 1.8%. That range describes sensitivity to the saved assignments, not a confidence interval. Fold provenance is documented in [`data/FOLD_PROVENANCE.txt`](../data/FOLD_PROVENANCE.txt); R recomputes training-only predictions without regenerating those assignments.

## Exploratory prefecture summaries

[`analysis/03_prefecture_exploration.R`](../analysis/03_prefecture_exploration.R) adds a descriptive check **after inspecting the regional results**, using the same sample and brand weights. It summarizes Shikoku's four prefectures and Kanto's seven, including regional means with each prefecture removed.

Kochi contributes 22 of Shikoku's 51 brands and has mean f5 = 0.429; the other 29 average 0.300, versus 0.356 for all Shikoku. Kanto prefecture means range from 0.271 to 0.307. Removing any one leaves Kanto's mean between 0.279 and 0.285. These summaries describe the sample composition; the script adds no prefecture-level hypothesis tests.

## Reading the results

All files below are in [`results/`](../results/). Numerical CSV outputs retain precision; the report rounds values for display.

| File | Main contents |
|---|---|
| `model_summary.csv`, `overall_tests.csv` | Sample summaries, R², sums of squared errors; test statistics, degrees of freedom, and p-values. |
| `coefficients_cluster_CR1.csv` | Estimates, cluster SEs, interval endpoints, and pointwise p-values. |
| `region_statistics.csv` | Region counts, mean/SD, clustered intervals, `equal_brewery_mean`, and `weight_change` = brewery-weighted minus brand-weighted mean. |
| `cv_metrics.csv`, `cv_predictions_primary.csv` | Primary RMSE/MAE and each brand's observed score, fold, and two held-out predictions. |
| `cv_20_seeds.csv`, `cv_fold_sizes.csv` | Metrics for each split and brewery/brand counts for each fold. |
| `normalization_check.csv`, `residuals.csv`, `qq_points.csv` | Unit-norm/reconstruction errors and model diagnostics. |
| `prefecture_exploration.csv` | Prefecture counts/means, brand share, `mean_excluding_prefecture`, and `change_when_excluded` = excluding-prefecture minus full-region mean. |
| `verification.csv`, `input_checksums.csv` | Numerical checks and analysis-input hashes. |

[`analysis/02_build_figures.R`](../analysis/02_build_figures.R) draws the three report figures from these results. [`00_RUN_REPORT.R`](../00_RUN_REPORT.R) runs cleaning, checks the rebuilt sample against the included analysis data, and runs the analyses and figure generation.
