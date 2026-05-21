# R/ingest.R
# Ingests installation records from Google BigQuery and CSV sources
# Returns a cleaned tibble ready for validation

library(bigrquery)
library(readr)
library(dplyr)
library(lubridate)

#' Ingest installations from BigQuery
#'
#' @param project GCP project ID
#' @param dataset BigQuery dataset name
#' @param table   BigQuery table name
#' @return tibble of raw installation records
ingest_from_bq <- function(project, dataset = "retrofit_data", table = "installations") {
  message(sprintf("[ingest] Reading from BigQuery: %s.%s.%s", project, dataset, table))

  sql <- sprintf("
    SELECT
      installation_id,
      uprn,
      address_line_1,
      postcode,
      local_authority,
      region,
      measure_type,
      floor_area_m2,
      baseline_epc_rating,
      installation_date,
      installer_id,
      scheme_code,
      created_at
    FROM `%s.%s.%s`
    WHERE installation_date >= DATE_SUB(CURRENT_DATE(), INTERVAL 24 MONTH)
    ORDER BY installation_date DESC
  ", project, dataset, table)

  bq_project_query(project, sql) |>
    bq_table_download() |>
    as_tibble()
}

#' Ingest installations from a local CSV file
#'
#' @param path Path to CSV file
#' @return tibble of raw installation records
ingest_from_csv <- function(path) {
  message(sprintf("[ingest] Reading from CSV: %s", path))

  col_spec <- cols(
    installation_id  = col_character(),
    uprn             = col_character(),
    address_line_1   = col_character(),
    postcode         = col_character(),
    local_authority  = col_character(),
    region           = col_character(),
    measure_type     = col_character(),
    floor_area_m2    = col_double(),
    baseline_epc_rating = col_character(),
    installation_date = col_date(format = "%Y-%m-%d"),
    installer_id     = col_character(),
    scheme_code      = col_character(),
    created_at       = col_datetime()
  )

  read_csv(path, col_types = col_spec, show_col_types = FALSE)
}

#' Combine BigQuery and CSV sources, deduplicate on installation_id
#'
#' @param bq_data   tibble from BigQuery (or NULL)
#' @param csv_data  tibble from CSV (or NULL)
#' @return combined, deduplicated tibble
combine_sources <- function(bq_data = NULL, csv_data = NULL) {
  sources <- Filter(Negate(is.null), list(bq_data, csv_data))
  if (length(sources) == 0) stop("No data sources provided")

  combined <- bind_rows(sources)

  n_before <- nrow(combined)
  combined <- combined |> distinct(installation_id, .keep_all = TRUE)
  n_after  <- nrow(combined)

  if (n_before > n_after) {
    message(sprintf("[ingest] Removed %d duplicate installation_id(s)", n_before - n_after))
  }

  message(sprintf("[ingest] Total records after combine: %d", n_after))
  combined
}
