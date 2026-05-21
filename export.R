# R/export.R
# Generates submission-ready CSV files and audit logs
# Outputs comply with DESNZ ECO4/GBIS reporting standards

library(dplyr)
library(readr)
library(lubridate)
library(stringr)

#' Export submission-ready CSV for DESNZ/Ofgem reporting
#'
#' Selects and renames columns to match submission template specification.
#' Only includes records with validation_flag == "PASS".
#'
#' @param df       Processed tibble with all calculated columns
#' @param out_dir  Output directory path
#' @param scheme   Scheme code (e.g. "ECO4", "GBIS")
#' @return Path to written file
export_submission_csv <- function(df, out_dir = "outputs", scheme = "ECO4") {
  dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)

  submission_df <- df |>
    filter(validation_flag == "PASS", scheme_code == scheme) |>
    select(
      Installation_ID        = installation_id,
      UPRN                   = uprn,
      Address                = address_line_1,
      Postcode               = postcode,
      Local_Authority        = local_authority,
      Region                 = region,
      Measure_Type           = measure_type,
      Floor_Area_m2          = floor_area_m2,
      Baseline_EPC           = baseline_epc_rating,
      Installation_Date      = installation_date,
      Annual_Carbon_kgCO2    = annual_carbon_kgco2,
      Lifetime_Carbon_tCO2e  = lifetime_carbon_tco2e,
      Crediting_Years        = crediting_years,
      Social_Value_Score     = social_value_score,
      Scheme_Code            = scheme_code,
      Installer_ID           = installer_id
    )

  filename <- sprintf("%s_submission_%s_%s.csv",
                      scheme,
                      format(Sys.Date(), "%Y%m%d"),
                      format(Sys.time(), "%H%M%S"))
  path <- file.path(out_dir, filename)
  write_csv(submission_df, path)

  message(sprintf("[export] Submission CSV written: %s (%d records)", path, nrow(submission_df)))
  path
}

#' Write audit log — records every pipeline run with stats and change log
#'
#' @param df           Processed tibble
#' @param summary      List from validation_summary()
#' @param out_dir      Output directory path
#' @return Path to audit log file
write_audit_log <- function(df, summary, out_dir = "outputs") {
  dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)

  log_path <- file.path(out_dir, "audit_log.csv")

  entry <- tibble(
    run_timestamp      = format(Sys.time(), "%Y-%m-%d %H:%M:%S"),
    total_records      = summary$total,
    pass_count         = summary$pass_count,
    fail_count         = summary$fail_count,
    pass_rate_pct      = summary$pass_rate,
    total_carbon_tco2e = round(sum(df$lifetime_carbon_tco2e, na.rm = TRUE), 2),
    schemes_present    = paste(unique(df$scheme_code), collapse = ", "),
    top_issue          = names(summary$top_issues)[1] %||% "none"
  )

  if (file.exists(log_path)) {
    existing <- read_csv(log_path, show_col_types = FALSE)
    entry    <- bind_rows(existing, entry)
  }

  write_csv(entry, log_path)
  message(sprintf("[export] Audit log updated: %s", log_path))
  log_path
}

# Null coalescing helper
`%||%` <- function(a, b) if (!is.null(a) && length(a) > 0) a else b
