# Data dictionary

The analysis uses a saved Sakenowa snapshot downloaded on October 31, 2026. The observation is a **brand**: a brand can cover multiple products and batches. `brewery_id` groups brands for inference and validation. Files use UTF-8; empty CSV cells represent missing values.

## Analysis sample

[`data/sake_analysis.csv`](../data/sake_analysis.csv) contains 1,419 brands from 975 breweries. `brand_id` is unique.

| Field | Meaning |
|---|---|
| `source_row` | One-based data-row position in the included master CSV, excluding its header. |
| `brand_id`, `brand_name` | Sakenowa brand identifier and name. |
| `brewery_id`, `brewery_name` | Brewery identifier and name; the positive integer ID defines the cluster. A missing name does not exclude an otherwise valid ID. |
| `area_id`, `area_name` | Prefecture code and Japanese name. The analysis retains codes 1–47. |
| `region` | Eight-region grouping below; Kanto is the regression reference. |
| `f1_latest`–`f6_latest` | Six dimensionless flavor coordinates from the saved API snapshot, each in [0, 1]. `_latest` identifies that snapshot, not a live update. |
| `flavor_snapshot_utc` | Retrieval timestamp copied from the flavor-chart log. |
| `missing_brewery_name` | Logical flag indicating a missing brewery name. |

| Coordinate | Sakenowa label | English description used in the report |
|---|---|---|
| `f1_latest` | 華やか | Aromatic |
| `f2_latest` | 芳醇 | Rich and mellow |
| `f3_latest` | 重厚 | Full-bodied |
| `f4_latest` | 穏やか | Restrained |
| `f5_latest` | ドライ | Dry |
| `f6_latest` | 軽快 | Light and brisk |

The English descriptions are the author's renderings. The response, `f5_latest`, describes dryness as represented in users' comments. The six coordinates have unit Euclidean norm: their **squared values sum to approximately 1**, rather than their values summing to 1. A higher `f5_latest` means greater relative prominence of dryness within the profile; it is not a sugar measurement or sake meter value. The other coordinates therefore cannot be treated as independent predictors of this response.

## Geographic mapping and coverage

[`data/region_map.csv`](../data/region_map.csv) has 47 rows, keyed by `area_id`, with `region` and its Chinese display label, `region_zh`.

| Region | Prefecture codes |
|---|---|
| Hokkaido | 1 |
| Tohoku | 2–7 |
| Kanto | 8–14 |
| Chubu | 15–23 |
| Kinki | 24–30 |
| Chugoku | 31–35 |
| Shikoku | 36–39 |
| Kyushu and Okinawa | 40–47 |

This mapping places Niigata in Chubu and Mie in Kinki. Kochi is code 39.

[`data/region_coverage.csv`](../data/region_coverage.csv) has one row per region:

| Field | Meaning |
|---|---|
| `region`, `region_zh` | English grouping and Chinese display label. |
| `n_master` | Source-master brands assigned to that region. |
| `n_complete_profile` | Brands with all six snapshot coordinates observed. |
| `n_analysis` | Brands retained after all analysis filters. |
| `n_breweries` | Distinct breweries among retained brands. |
| `profile_coverage` | `n_complete_profile / n_master`, stored as a proportion. |

## Cross-validation memberships

[`data/cv_folds_20.csv`](../data/cv_folds_20.csv) has 19,500 rows: 975 breweries × 20 five-fold assignments. The composite key is (`seed`, `brewery_id`).

| Field | Meaning |
|---|---|
| `seed` | Split identifier, 20261110–20261129; 20261110 is the primary split. |
| `brewery_id` | Brewery held together across all its brands. |
| `region` | Region used for stratification. |
| `fold` | Held-out fold, 1–5. Each fold contains 195 breweries. |

The file contains memberships, not predictions. R reads these assignments and recomputes predictions from training observations. [`FOLD_PROVENANCE.txt`](../data/FOLD_PROVENANCE.txt) records how the assignments were originally generated.

## Saved inputs

All input files are under [`cleaning/input/`](../cleaning/input/).

| File | Fields used by the pipeline |
|---|---|
| `sake_master.csv` | A 12-column subset of a previously merged archival master, preserving its 3,306 rows, row order, and retained values. Six identity columns are `brand_id`, `brand_name`, `brewery_id`, `brewery_name`, `area_id`, and `area_name`; saved `f1_latest`–`f6_latest` columns verify the rebuilt join. |
| `flavor-charts.json` | `flavorCharts` contains 1,421 records with `brandId` and `f1`–`f6`; `brandId` joins to the master's `brand_id`. The top-level `copyright` preserves source attribution. |
| `retrieval_log.json` | The `flavor-charts` entry supplies `endpoint`, `retrieved_at_utc`, `status`, and `rows`. Other entries describe retrievals outside this analysis. |
| `input_manifest.csv` | `file` and `md5` identify the input bytes checked before cleaning. |

The saved flavor charts are aggregated scores; this analysis does not process individual review text. Source information is recorded in [`SOURCE.txt`](../cleaning/input/SOURCE.txt).
