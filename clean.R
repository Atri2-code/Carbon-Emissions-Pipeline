# R/clean.R
# Validates and cleans raw installation records
# Flags records that fail compliance rules without dropping them
# Returns a tibble with a `validation_flag` column

library(dplyr)
library(stringr)
library(lubridate)

# ── Constants ──────────────────────────────────────────────────────────────────

VALID_EPC_RATINGS  <- c("A", "B", "C", "D", "E", "F", "G")
VALID_MEASURE_TYPES <- c(
  "cavity_wall_insulation",
  "loft_insulation",
  "solid_wall_insulation",
  "underfloor_insulation",
  "air_source_heat_pump",
  "ground_source_heat_pump",
  "solar_pv",
  "solar_thermal",
  "double_glazing",
  "triple_glazing",
  "draught_proofing"
)
VALID_SCHEME_CODES <- c("ECO4", "GBIS", "HUG2", "LAD3")
MIN_FLOOR_AREA_M2  <- 10
MAX_FLOOR_AREA_M2  <- 1000
MIN_DATE           <- as.Date("2020-01-01")

# ── Validation rules ───────────────────────────────────────────────────────────

#' Apply all validation rules to a dataset
#'
#' @param df tibble of raw installation records
#' @return tibble with added columns:
#'   - validation_flag: "PASS" | "FAIL"
#'   - validation_issues: comma-separated list of failed rules
validate <- function(df) {
  df |>
    mutate(
      # Individual rule flags
      .uprn_missing        = is.na(uprn) | uprn == "",
      .epc_invalid         = !toupper(baseline_epc_rating) %in% VALID_EPC_RATINGS,
      .measure_invalid     = !measure_type %in% VALID_MEASURE_TYPES,
      .floor_area_invalid  = is.na(floor_area_m2) |
                             floor_area_m2 < MIN_FLOOR_AREA_M2 |
                             floor_area_m2 > MAX_FLOOR_AREA_M2,
      .date_invalid        = is.na(installation_date) |
                             installation_date < MIN_DATE |
                             installation_date > Sys.Date(),
      .scheme_invalid      = !scheme_code %in% VALID_SCHEME_CODES,
      .postcode_invalid    = !str_detect(
                               coalesce(postcode, ""),
                               "^[A-Z]{1,2}[0-9][0-9A-Z]?\\s?[0-9][A-Z]{2}$"
                             )
    ) |>
    mutate(
      validation_issues = paste0(
        if_else(.uprn_missing,       "MISSING_UPRN; ",        ""),
        if_else(.epc_invalid,        "INVALID_EPC; ",         ""),
        if_else(.measure_invalid,    "INVALID_MEASURE; ",     ""),
        if_else(.floor_area_invalid, "INVALID_FLOOR_AREA; ",  ""),
        if_else(.date_invalid,       "INVALID_DATE; ",        ""),
        if_else(.scheme_invalid,     "INVALID_SCHEME; ",      ""),
        if_else(.postcode_invalid,   "INVALID_POSTCODE; ",    "")
      ) |> str_trim(),
      validation_flag = if_else(
        .uprn_missing | .epc_invalid | .measure_invalid |
        .floor_area_invalid | .date_invalid | .scheme_invalid,
        "FAIL", "PASS"
      )
    ) |>
    select(-starts_with(".")) |>
    mutate(
      # Normalise EPC to uppercase
      baseline_epc_rating = toupper(baseline_epc_rating)
    )
}

#' Summarise validation results
#'
#' @param df validated tibble
#' @return list with pass_rate, fail_count, issue_summary
validation_summary <- function(df) {
  total <- nrow(df)
  pass  <- sum(df$validation_flag == "PASS")
  fail  <- total - pass

  issue_counts <- df |>
    filter(validation_flag == "FAIL") |>
    pull(validation_issues) |>
    str_split("; ") |>
    unlist() |>
    table() |>
    sort(decreasing = TRUE)

  list(
    total      = total,
    pass_count = pass,
    fail_count = fail,
    pass_rate  = round(pass / total * 100, 1),
    top_issues = head(issue_counts, 5)
  )
}
