
require(tidyverse)
require(readxl)

# Load data
path <- "/Users/alvaroaguado/repos/general-tests-repo/data/raw/LandingQ1.xlsx"

sh  <- readxl::excel_sheets(path)
dataB26 <- readxl::read_xlsx(path, sheet = sh[6])

# Filter data to keep only Entry Markets

subB26 <- dataB26  %>% 
    dplyr::filter(
        Channel == "Rx+OTC",
        Metric %in% c("Market Value", "Market Units"), 
        `WWP/Boost` == "Entry Market"
        )  %>% 
    dplyr::select(Country, Zone, Category, `Sub Category`, Metric, 
    `2023-01`,`2023-02`,`2023-03`,
    `2024-01`,`2024-02`,`2024-03`,
    `2025-01`,`2025-02`,`2025-03`
    )


# Compute Growth rates for Jan, Feb, Mar across years (2024 vs 2023, 2025 vs 2024)
subB26_with_growth_rates <- subB26 %>% # nolint
  mutate(across(`2023-01`:`2025-03`, \(x) as.numeric(x))) %>%
  mutate(
    gr_24_Jan = `2024-01` / `2023-01` - 1,
    gr_25_Jan = `2025-01` / `2024-01` - 1,
    gr_24_Feb = `2024-02` / `2023-02` - 1,
    gr_25_Feb = `2025-02` / `2024-02` - 1,
    gr_24_Mar = `2024-03` / `2023-03` - 1,
    gr_25_Mar = `2025-03` / `2024-03` - 1
  )


# ============================================================
# MANAGEMENT SUMMARY — Q1 2026 FORECAST ADJUSTMENT METHODOLOGY
#
# When January actuals come in above or below our forecast, we
# do not simply accept the original Feb and March forecasts at
# face value. History shows that a strong or weak January tends
# to carry some momentum into the rest of the quarter. The size
# of that carry-over, however, varies by Zone.
#
# To estimate it, we look at Q1 data from 2024 and 2025: in each
# of those years, we measure how much of January's growth rate
# deviation showed up again in February and March. That gives us
# a "pass-through rate" per Zone — essentially, for every 1 point
# that January misses (or beats) its forecast, how many points
# does February (or March) tend to move in the same direction?
#
# Because we only have two years of history, we guard against
# over-fitting to a single unusual year in two ways:
#   1. We cap extreme growth rates before fitting (winsorization),
#      so one outlier year cannot distort the estimate.
#   2. We anchor each Zone's pass-through rate to the overall
#      cross-Zone pattern, pulling it back toward the average
#      when a Zone's own history is too thin to be reliable.
#      The more consistent a Zone's own signal, the more weight
#      it receives relative to the cross-Zone average.
#
# The output is a pass-through factor for Feb and Mar, by Zone
# and by Metric (Value / Units). To apply it:
#
#   Adjusted Feb forecast = Original Feb forecast
#                         + Pass-through factor × January miss
#
# A factor of 0.7 means a 5pp January miss leads to a 3.5pp
# downward revision to the February growth rate forecast.
# ============================================================

# --- Step 1: Aggregate absolute values to Zone level ---
zone_abs <- subB26 %>%
  mutate(across(`2023-01`:`2025-03`, as.numeric)) %>%
  group_by(Zone, Metric) %>%
  summarise(across(`2023-01`:`2025-03`, \(x) sum(x, na.rm = TRUE)), .groups = "drop")

# --- Step 2: Zone-level YoY growth rates ---
zone_gr <- zone_abs %>%
  transmute(
    Zone, Metric,
    gr_Jan_24 = `2024-01` / `2023-01` - 1,
    gr_Jan_25 = `2025-01` / `2024-01` - 1,
    gr_Feb_24 = `2024-02` / `2023-02` - 1,
    gr_Feb_25 = `2025-02` / `2024-02` - 1,
    gr_Mar_24 = `2024-03` / `2023-03` - 1,
    gr_Mar_25 = `2025-03` / `2024-03` - 1
  )

# --- Step 3: Long format — one row per Zone x Metric x Year ---
zone_gr_long <- zone_gr %>%
  pivot_longer(
    cols          = starts_with("gr_"),
    names_to      = c("month", "year"),
    names_pattern = "gr_(Jan|Feb|Mar)_(\\d+)",
    values_to     = "gr"
  ) %>%
  pivot_wider(names_from = month, values_from = gr) %>%
  filter(is.finite(Jan) & is.finite(Feb) & is.finite(Mar))

# --- Step 3b: Winsorize growth rates ---
# With only 2 years per zone, one extreme observation can dominate.
# Clip each GR column at the 10th/90th percentile of the pooled
# distribution (all zones and years combined). 10/90 is intentionally
# tighter than the common 5/95 given how sparse the data is; it
# removes outlier leverage while preserving genuine zone differences.
winsorize <- function(x, probs = c(0.10, 0.90)) {
  bounds <- quantile(x, probs = probs, na.rm = TRUE)
  pmin(pmax(x, bounds[[1]]), bounds[[2]])
}

zone_gr_long <- zone_gr_long %>%
  mutate(across(c(Jan, Feb, Mar), winsorize))

# --- Step 4: Global (pooled) regression — used as prior ---
# Pools all Zone x Year observations; gives stable estimates when
# per-zone history is thin (only 2 years).
lm_feb <- lm(Feb ~ Jan, data = zone_gr_long)
lm_mar <- lm(Mar ~ Jan, data = zone_gr_long)

global <- list(
  alpha_feb = coef(lm_feb)[["(Intercept)"]],
  beta_feb  = coef(lm_feb)[["Jan"]],
  sigma_feb = sigma(lm_feb),
  alpha_mar = coef(lm_mar)[["(Intercept)"]],
  beta_mar  = coef(lm_mar)[["Jan"]],
  sigma_mar = sigma(lm_mar)
)

cat("=== Global (pooled) pass-through prior ===\n")
cat(sprintf("  Feb: alpha=%.4f  beta=%.4f  sigma=%.4f\n",
            global$alpha_feb, global$beta_feb, global$sigma_feb))
cat(sprintf("  Mar: alpha=%.4f  beta=%.4f  sigma=%.4f\n",
            global$alpha_mar, global$beta_mar, global$sigma_mar))

# --- Step 5: Bayesian zone-level update (partial pooling) ---
# Prior:      beta ~ N(beta_global, prior_sd^2)
# Likelihood: (GR_target - alpha_global) = beta * GR_Jan + eps
#             eps ~ N(0, sigma_global^2)
# Posterior:  beta | data ~ N(post_mean, post_sd^2)   [conjugate Normal-Normal]
#
# prior_sd = 0.5 → moderately wide; a zone can deviate ~±50pp from global beta.
# Increase prior_sd to trust zone data more; decrease to shrink harder to global.
prior_sd <- 0.5

bayes_beta <- function(jan, target, alpha0, beta0, sigma_obs, prior_sd) {
  y          <- target - alpha0          # partial out global intercept
  prior_prec <- 1 / prior_sd^2
  like_prec  <- sum(jan^2) / sigma_obs^2
  post_prec  <- prior_prec + like_prec
  post_mean  <- (beta0 * prior_prec + sum(jan * y) / sigma_obs^2) / post_prec
  post_sd    <- sqrt(1 / post_prec)
  c(mean = post_mean, sd = post_sd)
}

adj_factors <- zone_gr_long %>%
  group_by(Zone, Metric) %>%
  group_modify(function(df, keys) {
    feb <- bayes_beta(df$Jan, df$Feb,
                      global$alpha_feb, global$beta_feb, global$sigma_feb, prior_sd)
    mar <- bayes_beta(df$Jan, df$Mar,
                      global$alpha_mar, global$beta_mar, global$sigma_mar, prior_sd)
    tibble(
      n_years         = nrow(df),
      # Pass-through coefficient: pp of Feb/Mar miss per pp of Jan miss
      Feb_passthrough = feb[["mean"]],
      Feb_pt_sd       = feb[["sd"]],   # posterior uncertainty
      Mar_passthrough = mar[["mean"]],
      Mar_pt_sd       = mar[["sd"]]
    )
  }) %>%
  ungroup()

cat("\n=== Bayesian Adjustment Factors by Zone x Metric ===\n")
cat("(Feb/Mar_passthrough = pp adjustment per 1pp Jan miss)\n\n")
print(adj_factors)

# --- Step 6: Application helper ---
# Provide Jan actuals and forecasts (as named vectors by Zone) to get
# the adjusted Feb/Mar growth rate forecasts.
#
# Example usage (fill in real values):
# jan_miss_by_zone <- c(Zone1 = -0.03, Zone2 = -0.05)  # actual - forecast
# fcst_feb_by_zone <- c(Zone1 =  0.08, Zone2 =  0.06)
# fcst_mar_by_zone <- c(Zone1 =  0.07, Zone2 =  0.05)
#
# adj_value <- adj_factors %>%
#   filter(Metric == "Market Value") %>%
#   mutate(
#     jan_miss        = jan_miss_by_zone[Zone],
#     Feb_adj_fcst    = fcst_feb_by_zone[Zone] + Feb_passthrough * jan_miss,
#     Mar_adj_fcst    = fcst_mar_by_zone[Zone] + Mar_passthrough * jan_miss
#   )

adj_factors %>%
  filter(Metric == "Market Value") %>%
  select(Zone, Feb_passthrough, Mar_passthrough) %>%
  clipr::write_clip()


# ============================================================
# JAN 2026 DEVIATION ANALYSIS
# Decompose actual vs projected deviation by Zone and Category.
#
# Assumes subDive_26 (actuals) and subB26_26 (projections) share
# the key columns: Country, Zone, Category, `Sub Category`, Metric
# and each has a `2026-01` column for January 2026 values.
# The 2025-01 base for GR deviation comes from subB26.
#
# Three outputs:
#   1. Total deviation by Category across ALL zones
#   2. Zone x Category breakdown for PRIORITY zones
#   3. Zone-level GR summary for priority zones
# ============================================================

priority_zones <- c(
  "Central & Eastern Europe", "Eurasia", "France", "Germany",
  "Italy", "Western Europe", "Brazil", "Mexico"
)

# Join keys: subDive_26 uses different column names and may lack Zone.
# Rename first, then diagnose coverage before committing to the join.
dive_prep <- subDive_26 %>%
  rename(
    Category        = `04 Category`,
    `Sub Category`  = `03 Sub Category`
  ) %>%
  mutate(Metric = "Market Value")   # subDive_26 is Value only

# --- JOIN DIAGNOSTIC ---
# Run this block to understand which key values are not matching.
# Check each dimension independently so you can pinpoint the gap.

cat("\n=== JOIN DIAGNOSTIC ===\n")

# 1. Countries present in one frame but not the other
dive_countries  <- unique(trimws(dive_prep$Country))
b26_countries   <- unique(trimws(subB26_26$Country))
cat("\nCountries in subDive_26 NOT in subB26_26:\n")
print(setdiff(dive_countries, b26_countries))
cat("\nCountries in subB26_26 NOT in subDive_26:\n")
print(setdiff(b26_countries, dive_countries))

# 2. Categories
dive_cats <- unique(trimws(dive_prep$Category))
b26_cats  <- unique(trimws(subB26_26$Category))
cat("\nCategories in subDive_26 NOT in subB26_26:\n")
print(setdiff(dive_cats, b26_cats))
cat("\nCategories in subB26_26 NOT in subDive_26:\n")
print(setdiff(b26_cats, dive_cats))

# 3. Sub Categories
dive_subs <- unique(trimws(dive_prep$`Sub Category`))
b26_subs  <- unique(trimws(subB26_26$`Sub Category`))
cat("\nSub Categories in subDive_26 NOT in subB26_26:\n")
print(setdiff(dive_subs, b26_subs))
cat("\nSub Categories in subB26_26 NOT in subDive_26:\n")
print(setdiff(b26_subs, dive_subs))

# 4. Row counts before and after join (sanity check on match rate)
cat(sprintf("\nRows in dive_prep:  %d\n", nrow(dive_prep)))
cat(sprintf("Rows in subB26_26:  %d\n", nrow(subB26_26)))

# --- JOIN: actuals x projections x base ---
# Trim whitespace on join keys to avoid invisible mismatches.
# Zone is taken from subB26_26 (the projection side), as subDive_26
# may not carry Zone or may label it differently.
trim_join_keys <- function(df) {
  df %>% mutate(across(c(Country, Category, `Sub Category`), trimws))
}

join_keys <- c("Country", "Category", "Sub Category")

dev_raw <- dive_prep %>%
  trim_join_keys() %>%
  mutate(
    actual_jan26 = as.numeric(`Jan 2026`),
    actual_jan25 = as.numeric(`Jan 2025`)
  ) %>%
  select(all_of(join_keys), Metric, actual_jan26, actual_jan25) %>%
  inner_join(
    subB26_26 %>%
      trim_join_keys() %>%
      mutate(
        proj_jan26 = as.numeric(`2026-01`),
        proj_jan25 = as.numeric(`2025-01`)
      ) %>%
      select(all_of(join_keys), Zone, Metric, proj_jan26, proj_jan25),
    by = join_keys
  ) %>%
  # Zone and Metric now come from subB26_26 (the projection side)
  left_join(
    subB26 %>%
      trim_join_keys() %>%
      mutate(base_jan25 = as.numeric(`2025-01`)) %>%
      select(all_of(join_keys), Zone, Metric, base_jan25),
    by = c(join_keys, "Zone", "Metric")
  ) %>%
  mutate(
    dev_abs           = actual_jan26 - proj_jan26,
    dev_gr_contrib_pp = dev_abs / base_jan25 * 100
  )

cat(sprintf("Rows after join:    %d\n", nrow(dev_raw)))
cat("(If much lower than dive_prep, the diagnostic above shows why.)\n")

# ============================================================
# VIEW 1: Category contribution to TOTAL deviation (all zones)
# Answers: which Categories drove the overall miss?
# ============================================================
total_dev_by_cat <- dev_raw %>%
  group_by(Metric, Category) %>%
  summarise(
    dev_abs_total = sum(dev_abs, na.rm = TRUE),
    .groups = "drop"
  ) %>%
  group_by(Metric) %>%
  mutate(
    grand_total  = sum(dev_abs_total),
    pct_of_total = ifelse(
      grand_total != 0,
      dev_abs_total / grand_total * 100,
      NA_real_
    )
  ) %>%
  ungroup() %>%
  arrange(Metric, desc(abs(pct_of_total)))

cat("\n=== VIEW 1: Jan 2026 — Category share of TOTAL deviation ===\n")
print(total_dev_by_cat)

# ============================================================
# VIEW 2: Zone x Category — priority zones
# Answers: within each key zone, which Categories drove the miss?
# Shows absolute deviation, % of zone miss, and GR-pp contribution.
# ============================================================
dev_zone_cat <- dev_raw %>%
  filter(Zone %in% priority_zones) %>%
  group_by(Metric, Zone, Category) %>%
  summarise(
    dev_abs      = sum(dev_abs, na.rm = TRUE),
    base_jan25   = sum(base_jan25, na.rm = TRUE),
    .groups      = "drop"
  ) %>%
  group_by(Metric, Zone) %>%
  mutate(
    zone_dev_total  = sum(dev_abs),
    zone_base_total = sum(base_jan25),
    pct_of_zone_dev = ifelse(
      zone_dev_total != 0,
      dev_abs / zone_dev_total * 100,
      NA_real_
    ),
    # How many pp of Zone GR deviation does this Category explain?
    gr_pp_contribution = dev_abs / zone_base_total * 100
  ) %>%
  ungroup() %>%
  arrange(Metric, Zone, desc(abs(pct_of_zone_dev)))

cat("\n=== VIEW 2: Jan 2026 — Zone x Category deviation (priority zones) ===\n")
print(dev_zone_cat %>%
  select(Metric, Zone, Category,
         dev_abs, pct_of_zone_dev, gr_pp_contribution))

# ============================================================
# VIEW 3: Zone-level GR summary — actual vs projected
# Shows the total GR miss per zone to anchor the above breakdown.
# ============================================================
dev_zone_summary <- dev_raw %>%
  filter(Zone %in% priority_zones) %>%
  group_by(Metric, Zone) %>%
  summarise(
    actual_jan26  = sum(actual_jan26, na.rm = TRUE),
    proj_jan26    = sum(proj_jan26, na.rm = TRUE),
    base_jan25    = sum(base_jan25, na.rm = TRUE),
    dev_abs       = sum(dev_abs, na.rm = TRUE),
    .groups       = "drop"
  ) %>%
  mutate(
    gr_actual  = actual_jan26 / base_jan25 - 1,
    gr_proj    = proj_jan26   / base_jan25 - 1,
    gr_dev_pp  = (gr_actual - gr_proj) * 100
  ) %>%
  arrange(Metric, gr_dev_pp)

cat("\n=== VIEW 3: Jan 2026 — Zone GR actual vs projected ===\n")
print(dev_zone_summary %>%
  select(Metric, Zone, gr_actual, gr_proj, gr_dev_pp, dev_abs))