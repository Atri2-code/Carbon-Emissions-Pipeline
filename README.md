# 🌍 Carbon Emissions Data Pipeline

> An end-to-end R and SQL data pipeline for calculating carbon emissions reductions from domestic retrofit installations — modelled on DESNZ methodology and UK carbon crediting standards.

![R](https://img.shields.io/badge/R-4.3-blue) ![SQL](https://img.shields.io/badge/SQL-BigQuery-orange) ![License](https://img.shields.io/badge/license-MIT-green) ![Tests](https://img.shields.io/badge/tests-passing-brightgreen)

---

## 🧭 About

Built to understand how carbon credits are calculated from real-world retrofit data — the same problem space as domestic energy efficiency programmes (ECO4, GBIS) in the UK.

Given a dataset of retrofit installations (insulation, heat pumps, solar panels), the pipeline:

1. **Ingests** raw installation records from CSV and SQL sources
2. **Cleans & validates** data against compliance rules (missing values, outliers, audit flags)
3. **Calculates** carbon emissions reductions using Standard Assessment Procedure (SAP) methodology
4. **Scores** social value outcomes (fuel poverty reduction, health impact proxies)
5. **Outputs** submission-ready data files and audit-ready reports

---

## ✨ Features

- 📊 **SAP-based Carbon Calculations** — models emissions reductions per measure type (cavity wall, loft insulation, heat pumps, solar PV)
- 🔍 **Data Validation Engine** — flags missing UPRNs, invalid EPC ratings, duplicate installations, and out-of-range values
- 🗄️ **BigQuery Integration** — ingests from and writes to Google BigQuery via `bigrquery` R package
- 📈 **RStudio Dashboard** — interactive Shiny dashboard with measure-level breakdown, regional heatmaps, and trend analysis
- 📄 **Submission-Ready Output** — generates compliance-formatted CSV files with audit trail and change log
- 🔁 **Automated Pipeline** — scheduled R scripts with logging, error handling, and email alerts on failure

---

## 🏗️ Architecture

```
carbon-emissions-pipeline/
├── R/
│   ├── ingest.R              # Read from BigQuery + CSV sources
│   ├── clean.R               # Validation, deduplication, outlier detection
│   ├── calculate.R           # SAP carbon reduction calculations per measure
│   ├── social_value.R        # Fuel poverty and social value scoring
│   ├── export.R              # Submission-ready CSV + audit log generation
│   └── pipeline.R            # Orchestrator — runs full pipeline end-to-end
├── sql/
│   ├── schema.sql            # BigQuery table definitions
│   ├── installations.sql     # Installation data queries
│   └── validation_rules.sql  # SQL-based validation checks
├── dashboard/
│   └── app.R                 # Shiny dashboard — regional maps, trend charts
├── tests/
│   ├── test_clean.R          # testthat: validation rule coverage
│   ├── test_calculate.R      # testthat: carbon calculation accuracy
│   └── fixtures/             # Sample installation datasets
├── outputs/
│   └── .gitkeep
└── README.md
```

---

## 🚀 Getting Started

```r
# Install dependencies
install.packages(c("tidyverse", "bigrquery", "testthat", "shiny", "lubridate", "janitor"))

# Configure BigQuery credentials
Sys.setenv(GOOGLE_APPLICATION_CREDENTIALS = "path/to/credentials.json")

# Run full pipeline
source("R/pipeline.R")
run_pipeline(input_path = "data/installations.csv", bq_project = "your-gcp-project")
```

---

## 📊 Carbon Calculation Methodology

Each installation is scored using a simplified SAP 10.2 model:

```r
calculate_carbon_reduction <- function(measure_type, floor_area, baseline_epc) {
  # Baseline carbon intensity (kgCO2/m²/year) by EPC band
  baseline <- lookup_baseline(baseline_epc)
  
  # Improvement factor by measure type
  improvement <- lookup_improvement(measure_type)
  
  # Annual carbon reduction (kgCO2/year)
  carbon_reduction <- floor_area * baseline * improvement
  
  # Lifetime carbon reduction (tCO2e) — 25 year crediting period
  lifetime_reduction <- carbon_reduction * 25 / 1000
  
  return(lifetime_reduction)
}
```

---

## 📈 Dashboard

The Shiny dashboard provides:
- Regional heatmap of installations and carbon savings by local authority
- Measure-type breakdown (insulation vs heat pumps vs solar)
- Monthly trend analysis with YoY comparison
- Data quality scorecard — % records passing validation

---

## 🧪 Tests

```r
# Run test suite
testthat::test_dir("tests/")
```

Covers:
- Validation rules (missing fields, duplicate UPRNs, invalid EPC ratings)
- Carbon calculation accuracy against reference values
- Pipeline end-to-end with synthetic dataset

---

## 💡 What I Learned

- SAP 10.2 methodology for domestic energy efficiency rating
- How carbon credits are calculated and validated for UK government schemes (ECO4, GBIS)
- BigQuery best practices for large-scale tabular data (partitioning, clustering)
- Shiny dashboard design for non-technical stakeholders
- Audit-ready data pipeline design (change logs, validation flags, submission formats)

---

## 📌 Topics

`r` `sql` `bigquery` `carbon-accounting` `data-pipeline` `shiny` `rstudio` `emissions` `retrofit` `energy-efficiency` `data-validation` `compliance`

---

## 📄 License

MIT
