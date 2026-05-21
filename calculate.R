# R/calculate.R
# Calculates carbon emissions reductions per installation
# Uses a simplified SAP 10.2 methodology
# Returns tibble with carbon_reduction_kgco2_yr and lifetime_reduction_tco2e columns

library(dplyr)

# ── SAP 10.2 lookup tables ────────────────────────────────────────────────────

# Baseline carbon intensity (kgCO2/m²/year) by EPC band
# Based on UK national averages from SAP 10.2 and BRE data
BASELINE_CARBON <- c(
  "A" = 10,
  "B" = 25,
  "C" = 45,
  "D" = 65,
  "E" = 90,
  "F" = 115,
  "G" = 145
)

# Improvement factor by measure type (fractional reduction in carbon intensity)
# Based on DESNZ ECO4 and GBIS eligible measures guidance
IMPROVEMENT_FACTOR <- c(
  "cavity_wall_insulation"    = 0.18,
  "loft_insulation"           = 0.15,
  "solid_wall_insulation"     = 0.28,
  "underfloor_insulation"     = 0.08,
  "air_source_heat_pump"      = 0.55,
  "ground_source_heat_pump"   = 0.65,
  "solar_pv"                  = 0.12,
  "solar_thermal"             = 0.06,
  "double_glazing"            = 0.05,
  "triple_glazing"            = 0.07,
  "draught_proofing"          = 0.03
)

# Crediting period in years by measure type (DESNZ standard)
CREDITING_PERIOD <- c(
  "cavity_wall_insulation"    = 25,
  "loft_insulation"           = 40,
  "solid_wall_insulation"     = 36,
  "underfloor_insulation"     = 25,
  "air_source_heat_pump"      = 20,
  "ground_source_heat_pump"   = 20,
  "solar_pv"                  = 25,
  "solar_thermal"             = 20,
  "double_glazing"            = 25,
  "triple_glazing"            = 25,
  "draught_proofing"          = 15
)

# ── Calculation functions ──────────────────────────────────────────────────────

#' Calculate carbon reduction for a single installation
#'
#' @param measure_type     Character, one of VALID_MEASURE_TYPES
#' @param floor_area_m2    Numeric, treated floor area in m²
#' @param baseline_epc     Character, EPC rating A-G
#' @return list(annual_kgco2, lifetime_tco2e, crediting_years)
calculate_carbon_reduction <- function(measure_type, floor_area_m2, baseline_epc) {
  baseline    <- BASELINE_CARBON[toupper(baseline_epc)]
  improvement <- IMPROVEMENT_FACTOR[measure_type]
  period      <- CREDITING_PERIOD[measure_type]

  if (is.na(baseline) || is.na(improvement) || is.na(period)) {
    return(list(annual_kgco2 = NA_real_, lifetime_tco2e = NA_real_, crediting_years = NA_integer_))
  }

  annual_kgco2   <- floor_area_m2 * baseline * improvement
  lifetime_tco2e <- annual_kgco2 * period / 1000

  list(
    annual_kgco2    = round(annual_kgco2,   2),
    lifetime_tco2e  = round(lifetime_tco2e, 4),
    crediting_years = as.integer(period)
  )
}

#' Apply carbon calculations to a validated dataset (vectorised)
#'
#' @param df tibble with measure_type, floor_area_m2, baseline_epc_rating columns
#' @return df with added columns: annual_carbon_kgco2, lifetime_carbon_tco2e, crediting_years
calculate_all <- function(df) {
  df |>
    rowwise() |>
    mutate(
      .calc = list(calculate_carbon_reduction(measure_type, floor_area_m2, baseline_epc_rating)),
      annual_carbon_kgco2  = .calc$annual_kgco2,
      lifetime_carbon_tco2e = .calc$lifetime_tco2e,
      crediting_years      = .calc$crediting_years
    ) |>
    ungroup() |>
    select(-.calc)
}

#' Calculate social value score per installation
#' Simple proxy: fuel poverty weighting + carbon saving magnitude
#'
#' @param df tibble with baseline_epc_rating, lifetime_carbon_tco2e columns
#' @return df with added social_value_score column (0-100 scale)
calculate_social_value <- function(df) {
  # Higher EPC band = more fuel poverty risk = higher social value weight
  fuel_poverty_weight <- c("G" = 1.0, "F" = 0.85, "E" = 0.70,
                           "D" = 0.50, "C" = 0.30, "B" = 0.15, "A" = 0.05)

  max_lifetime <- max(df$lifetime_carbon_tco2e, na.rm = TRUE)

  df |>
    mutate(
      .fp_weight     = coalesce(fuel_poverty_weight[baseline_epc_rating], 0.5),
      .carbon_score  = coalesce(lifetime_carbon_tco2e / max_lifetime, 0),
      social_value_score = round((.fp_weight * 0.6 + .carbon_score * 0.4) * 100, 1)
    ) |>
    select(-.fp_weight, -.carbon_score)
}
