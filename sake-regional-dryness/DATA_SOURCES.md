# Data sources and attribution

The third-party sake data come from **[Sakenowa](https://sakenowa.com)**, operated by Aiiro Systems Inc. This repository contains processed Sakenowa data. The provider's [data documentation and usage terms](https://muro.sakenowa.com/sakenowa-data/) require clear attribution and a link to `https://sakenowa.com`. Keep this attribution with reused data and visualizations. The provider's terms apply to the source data; no project-wide open-source license is assigned here.

## Included inputs

| File | Provenance and role |
| --- | --- |
| `cleaning/input/flavor-charts.json` | Preserved API response from the [flavor-chart endpoint](https://muro.sakenowa.com/sakenowa-data/api/flavor-charts), retrieved October 31, 2026 at 06:15:32.736 UTC; 1,421 profiles. |
| `cleaning/input/sake_master.csv` | A column subset of the project's previously merged brand master table, retaining all 3,306 rows in their original order. It is a processed table rather than an untouched API response. |
| `cleaning/input/retrieval_log.json` | Original retrieval metadata. It also records two tag requests from the same collection session; those tag payloads are not used by this analysis and are not included. |
| `cleaning/input/input_manifest.csv` | MD5 checksums used by the cleaning script to verify the three included input files. |
| `data/sake_analysis.csv` | The 1,419-brand analysis sample produced by the cleaning rules. |
| `data/cv_folds_20.csv` | Project-generated brewery-level fold memberships for 20 validation splits. See `data/FOLD_PROVENANCE.txt`. |

The public master table retains six identity fields (`brand_id`, `brand_name`, `brewery_id`, `brewery_name`, `area_id`, `area_name`) and six saved flavor fields (`f1_latest` through `f6_latest`). The 48 unused columns from the 60-column working table are omitted. Every retained value and the row order are preserved. The saved flavor columns are used to check the reconstructed join against the separate flavor JSON; the analysis does not fill missing values from older profiles.

The original merged master-table SHA-256 was:

```text
e1f80df9e95f0951ae9bd49ff2e1141981352c3a313452cf93db66e98aea6d06
```

The public 12-column master-table SHA-256 is:

```text
99e1691e670efbcdccfe10bbf6564eec67de20c035d92b03a13662d20d5eef8a
```

The separately retrieved original identity endpoints and an identity-table retrieval timestamp are not archived here. The October 31 timestamp identifies the flavor snapshot.

## Reuse

The archived inputs allow the reported sample and results to be reconstructed even as the live API changes. The repository contains numeric flavor profiles and brand/brewery metadata; it does not include individual users' review text or user profiles.

Project analysis and report: Daokang Jiang, 2026. Source-data ownership and usage terms remain with the provider. A separate license for the project code and report can be chosen by the author later.
