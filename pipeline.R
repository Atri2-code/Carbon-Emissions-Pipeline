# R/pipeline.R
# Orchestrates the full carbon emissions calculation pipeline:
#   ingest → validate → calculate → export → report

source("R/ingest.R")
source("R/clean.R")
source("R/calculate.R")
source("R/export.R")

library(dplyr)

#' Run the full carbon emissions pipeline
#'
#' @param input_path   Path to CSV input file (or NULL to use BigQuery only)
#' @param bq_project   GCP project ID (or NULL to use CSV only)
#' @param out_dir      Output directory for submission CSVs and audit log
#' @param schemes      Character vector of scheme codes to export
#' @return Invisibly, the fully processed tibble
run_pipeline <- function(input_path  = NULL,
                         bq_project  = NULL,
                         out_dir     = "outputs",
                         schemes     = c("ECO4", "GBIS")) {

  message("=" %>% strrep(60))
  message(sprintf(" Carbon Emissions Pipeline — %s", Sys.time()))
  message("=" %>% strrep(60))

  # ── Step 1: Ingest ──────────────────────────────────────────────────────────
  message("\n[Step 1] Ingesting data...")
  bq_data  <- if (!is.null(bq_project)) ingest_from_bq(bq_project) else NULL
  csv_data <- if (!is.null(input_path)) ingest_from_csv(input_path) else NULL
  raw      <- combine_sources(bq_data, csv_data)
  message(sprintf("         %d raw records loaded", nrow(raw)))

  # ── Step 2: Validate ────────────────────────────────────────────────────────
  message("\n[Step 2] Validating records...")
  validated <- validate(raw)
  summary   <- validation_summary(validated)
  message(sprintf("         Pass: %d / %d (%.1f%%)",
                  summary$pass_count, summary$total, summary$pass_rate))
  if (summary$fail_count > 0) {
    message(sprintf("         Top issue: %s", names(summary$top_issues)[1]))
  }

  # ── Step 3: Calculate ───────────────────────────────────────────────────────
  message("\n[Step 3] Calculating carbon reductions...")
  calculated <- validated |>
    filter(validation_flag == "PASS") |>
    calculate_all() |>
    calculate_social_value()

  total_carbon <- sum(calculated$lifetime_carbon_tco2e, na.rm = TRUE)
  message(sprintf("         Total lifetime carbon savings: %.2f tCO2e", total_carbon))

  # ── Step 4: Export ──────────────────────────────────────────────────────────
  message("\n[Step 4] Exporting submission files...")
  for (scheme in schemes) {
    scheme_count <- sum(calculated$scheme_code == scheme, na.rm = TRUE)
    if (scheme_count > 0) {
      export_submission_csv(calculated, out_dir, scheme)
    } else {
      message(sprintf("         No records for scheme: %s", scheme))
    }
  }
  write_audit_log(calculated, summary, out_dir)

  message("\n[Pipeline complete]")
  message("=" %>% strrep(60))
  invisible(calculated)
}
