# =============================================================================
# analysis_mirror.R
# Independent replication in R of the key SAS models (primary mixed model,
# Cox model, mediation). Agreement between SAS and R is a validation step.
#
# Input : data/derived/adcog.csv and data/derived/adsl.csv (exported by
#         sas/03_derive.sas)
# Run   : from the repository root, Rscript R/analysis_mirror.R
# Needs : install.packages(c("lme4", "lmerTest", "survival", "mediation",
#                            "dplyr", "readr", "ggplot2"))
# =============================================================================

suppressPackageStartupMessages({
  library(lme4); library(lmerTest); library(survival)
  library(mediation); library(dplyr); library(readr); library(ggplot2)
})

adcog <- read_csv("data/derived/adcog.csv", show_col_types = FALSE) |>
  mutate(site = factor(site), pid = factor(pid))
adsl  <- read_csv("data/derived/adsl.csv",  show_col_types = FALSE) |>
  mutate(site = factor(site))

dir.create("output", showWarnings = FALSE)
sink("output/R_mirror_results.txt", split = TRUE)

cat("\n==== 1. Primary linear mixed model (lmerTest, REML, Kenward-Roger) ====\n")
m1 <- lmer(comp ~ time_yrs * trt + site + age_c + female + educ_c + apoe4 +
             (1 + time_yrs | pid), data = adcog, REML = TRUE)
co <- summary(m1, ddf = "Kenward-Roger")$coefficients
print(round(co, 4))
est <- co["time_yrs:trt", ]
ci  <- est["Estimate"] + c(-1, 1) * qt(0.975, est["df"]) * est["Std. Error"]
cat(sprintf("\nSlope difference STRUCT - SG: %.4f (95%% CI %.4f to %.4f), p = %.4f\n",
            est["Estimate"], ci[1], ci[2], est["Pr(>|t|)"]))
cat("True value (composite scale): 0.0342\n")
print(VarCorr(m1))

cat("\n==== 2. Cox model, stratified by site ====\n")
surv <- adsl |> filter(t_event > 0)
cx <- coxph(Surv(t_event, event) ~ trt + age_c + female + educ_c + apoe4 + strata(site),
            data = surv, ties = "efron")
print(summary(cx)$conf.int)
cat("\nProportional hazards check (Schoenfeld residuals):\n")
print(cox.zph(cx))
cat("True HR for arm: 0.75\n")

cat("\n==== 3. Causal mediation via 12-month change in MVPA ====\n")
med <- adsl |>
  filter(!is.na(slope_ols), !is.na(dpa12), !is.na(age_c), !is.na(female),
         !is.na(educ_c), !is.na(apoe4), !is.na(pa0))
fit_m <- lm(dpa12 ~ trt + age_c + female + educ_c + apoe4 + pa0 + site, data = med)
fit_y <- lm(slope_ols ~ trt + dpa12 + age_c + female + educ_c + apoe4 + pa0 + site, data = med)
set.seed(20251209)
md <- mediate(fit_m, fit_y, treat = "trt", mediator = "dpa12",
              control.value = 0, treat.value = 1, boot = TRUE, sims = 1000)
print(summary(md))
cat("True values: NDE 0.0264, NIE 0.0078, total 0.0342, proportion mediated 22.9%\n")

sink()

# Figure: model-implied trajectories by arm
newd <- expand.grid(time_yrs = seq(0, 2, by = 0.25), trt = c(0, 1),
                    site = levels(adcog$site)[1], age_c = 0, female = 1,
                    educ_c = 0, apoe4 = 0)
newd$pred <- predict(m1, newdata = newd, re.form = NA)
newd$arm  <- factor(newd$trt, labels = c("Self-guided", "Structured"))
p <- ggplot(newd, aes(time_yrs * 12, pred, colour = arm)) +
  geom_line(linewidth = 1.2) +
  labs(x = "Months since randomization", y = "Predicted global composite (SD)",
       colour = NULL, title = "Model-implied cognitive trajectories (R replication)") +
  theme_minimal(base_size = 12) + theme(legend.position = "top")
ggsave("output/R_trajectories.png", p, width = 7, height = 4.5, dpi = 150)
