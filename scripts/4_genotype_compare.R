# 4 - GENOTYPE COMPARISON: N2 vs RM2209, accounting for worms in the same ring / plate not being independent.
#
# Inputs : output/_cache/3_build_dataset/ (worms_summary, worms_frames, recordings_summary)
# Outputs: output/4_genotype_compare/
#   GENOTYPE_REPORT.md         results, the statistical model in plain words, where the variation sits, caveats
#   genotype_stats.csv         one row per metric: means, RM2209 - N2 difference with 95% CI, mixed-model p (raw and
#                              Holm-adjusted across metrics), t-test on recording means, n worms / recordings, and the
#                              share of variation between plates / between rings / between worms
#   plots/genotype_violins.png one panel per metric; one column of dots per recording (P = plate, R = ring),
#                              dot colour = plate; diamonds = recording means; grey violin = all worms of a strain
#   plots/spread_by_recording.png  within-recording spread (SD) for every recording, by plate and ring
#
# Model per worm-level metric:  metric ~ genotype + (1 | plate) + (1 | plate:ring)          (lme4 / lmerTest)
#   plate:ring = the recording (5 worms in one ring); plate = round (all 3 rings of a round share a plate).
#   The genotype effect is tested against variation between recordings, not against the number of worms. Worms are
#   weighted by tracked time / 300 s so a worm split into several identities does not count as several full worms.
# Recording-level metrics (one value per recording): metric ~ genotype + (1 | plate).

source(file.path(Sys.getenv("WORMLAB_ROOT", "."), "scripts", "R", "utils_ids.R"))
source(proj_path("scripts", "R", "utils_plot.R"))
suppressPackageStartupMessages(suppressWarnings({ library(lme4); library(lmerTest) }))

log_msg("4 genotype comparison")
ws <- read_rds_out(3, "worms_summary.rds")[qc_pass == TRUE & duration_s >= CFG$stats$min_worm_duration_s]
wf <- read_rds_out(3, "worms_frames.rds")[worm_id %in% ws$worm_id]
key <- read_rds_out(3, "recordings_summary.rds")[data_status == "present"]
fps <- median(key$fps, na.rm = TRUE)

# ---- extra per-worm metrics ------------------------------------------------------------------------------------------
# Speed from centroid displacement over 1 s: robust to centroid jitter and to WormLab's head/tail mix-ups.
setorder(wf, worm_id, frame)
extra <- wf[, {
  ok <- !in_link_gap & !is.na(x_um)
  fr <- frame[ok]; x <- x_um[ok]; y <- y_um[ok]
  j <- match(fr + round(fps), fr)
  om <- omega_bend[ok]; om[is.na(om)] <- FALSE
  .(speed_1s_um_s = median(sqrt((x[j] - x)^2 + (y[j] - y)^2), na.rm = TRUE),
    omega_per_min = sum(om & !shift(om, fill = FALSE)) / (sum(ok) / fps / 60))
}, by = worm_id]
ws <- merge(ws, extra, by = "worm_id")
ws[, weight := duration_s / 300]

metrics <- data.table(
  metric = c("speed_1s_um_s", "reversals_per_min", "omega_per_min", "frac_idle", "mean_length_um", "frac_time_in_contact",
             "pct_worm_time_touching", "pct_worm_time_clumped"),
  label = c("Speed (um/s, 1 s windows)", "Reversals per min", "Omega bends per min", "Fraction of time idle",
            "Body length (um)", "Fraction of tracked time touching another worm",
            "% worm-time touching (per recording)", "% worm-time clumped (per recording)"),
  level = c(rep("worm", 6), rep("recording", 2)))

ws[, `:=`(genotype = factor(genotype, levels = c("N2", "RM2209")), plate_f = factor(plate), recording = factor(recording_id))]
key[, `:=`(genotype = factor(genotype, levels = c("N2", "RM2209")), plate_f = factor(plate))]

# ---- models ------------------------------------------------------------------------------------------------------------
fit_metric <- function(m, lab, level) {
  if (level == "worm") {
    d <- ws[!is.na(get(m)), .(y = get(m), genotype, plate_f, recording, w = weight)]
    fit <- suppressMessages(lmer(y ~ genotype + (1 | plate_f) + (1 | recording), data = d, weights = w, REML = TRUE))
    rec_means <- d[, .(y = weighted.mean(y, w)), by = .(recording, genotype)]
  } else {
    d <- key[!is.na(get(m)), .(y = get(m), genotype, plate_f)]
    fit <- suppressMessages(lmer(y ~ genotype + (1 | plate_f), data = d, REML = TRUE))
    rec_means <- d[, .(y, genotype)]
  }
  vc <- as.data.table(VarCorr(fit))
  v <- function(g) if (g %in% vc$grp) vc[grp == g, vcov] else NA_real_
  tot <- sum(vc$vcov)
  co <- summary(fit)$coefficients["genotypeRM2209", ]
  ci <- co[["Estimate"]] + c(-1, 1) * qt(0.975, co[["df"]]) * co[["Std. Error"]]
  tt <- t.test(y ~ genotype, data = rec_means)
  list(stats = data.table(metric = m, label = lab, level = level,
                          n_worms = if (level == "worm") nrow(d) else NA_integer_, n_recordings = nrow(rec_means),
                          mean_N2 = mean(rec_means[genotype == "N2", y]), mean_RM2209 = mean(rec_means[genotype == "RM2209", y]),
                          estimate_RM2209_minus_N2 = co[["Estimate"]], ci_low = ci[1], ci_high = ci[2], df = co[["df"]],
                          p_model = co[["Pr(>|t|)"]], p_recording_means_ttest = tt$p.value, singular_fit = isSingular(fit)),
       var = data.table(metric = m, level = level, var_between_plates = v("plate_f"), var_between_rings_within_plate = v("recording"),
                        var_within_ring = v("Residual"), share_plates = v("plate_f") / tot,
                        # per-recording metrics have one value per ring, so their residual is ring-to-ring variation
                        share_rings = if (level == "worm") v("recording") / tot else v("Residual") / tot,
                        share_within_ring = if (level == "worm") v("Residual") / tot else NA_real_))
}
fits <- lapply(seq_len(nrow(metrics)), function(i) fit_metric(metrics$metric[i], metrics$label[i], metrics$level[i]))
stats <- rbindlist(lapply(fits, `[[`, "stats"))
stats[, p_model_holm := p.adjust(p_model, "holm")]
setcolorder(stats, c("metric", "label", "level", "n_worms", "n_recordings", "mean_N2", "mean_RM2209", "estimate_RM2209_minus_N2",
                     "ci_low", "ci_high", "p_model", "p_model_holm", "p_recording_means_ttest"))
vcomp <- rbindlist(lapply(fits, `[[`, "var"))
sig3 <- function(d) { num <- names(d)[vapply(d, is.numeric, logical(1))]; copy(d)[, (num) := lapply(.SD, signif, 3), .SDcols = num] }
stats <- merge(stats, vcomp[, .(metric, share_plates, share_rings, share_within_ring)], by = "metric", sort = FALSE)
write_table(sig3(stats), 4, "genotype_stats.csv")

# ---- violins: one column of dots per recording, coloured by plate ---------------------------------------------------
plate_cols <- setNames(PAL_CAT[seq_len(uniqueN(key$plate))], sort(unique(key$plate)))
rec_pos <- key[order(genotype, plate, ring), .(recording_id, genotype, plate, ring)]
rec_pos[, x := as.numeric(genotype) * 10 + seq(-3.6, 3.6, length.out = .N), by = genotype]
rec_pos[genotype == "RM2209", x := 20 + seq(-2.4, 2.4, length.out = .N)]
rec_pos[, rec_lab := sprintf("P%d·R%d", plate, ring)]
fmt_p <- function(p) ifelse(p < 0.001, "p < 0.001", sprintf("p = %.3f", p))
stats[, strip := sprintf("%s\nRM2209 - N2 = %s [%s, %s], %s (Holm %s)", label, signif(estimate_RM2209_minus_N2, 2), signif(ci_low, 2),
                         signif(ci_high, 2), fmt_p(p_model), sub("p ", "", fmt_p(p_model_holm)))]
lvl <- setNames(stats$strip, stats$metric)
dots <- rbind(
  melt(ws, id.vars = c("worm_id", "recording_id", "genotype", "weight"), measure.vars = metrics[level == "worm", metric], variable.name = "metric", value.name = "y"),
  melt(key, id.vars = c("recording_id", "genotype"), measure.vars = metrics[level == "recording", metric], variable.name = "metric", value.name = "y")[, `:=`(worm_id = NA_character_, weight = 1)])
dots <- merge(dots[!is.na(y)], rec_pos[, .(recording_id, x, plate, ring)], by = "recording_id")
dots[, panel := factor(lvl[as.character(metric)], levels = lvl)]
set.seed(1)
dots[, xj := x + runif(.N, -0.35, 0.35) * !is.na(worm_id)]
means <- dots[!is.na(worm_id), .(y = weighted.mean(y, weight)), by = .(recording_id, panel, x, plate)]
viol <- copy(dots)[, xv := fifelse(genotype == "N2", 10, 20)]
p <- ggplot() +
  geom_violin(data = viol, aes(xv, y, group = genotype), fill = GRID, colour = NA, width = 9, scale = "width", trim = TRUE) +
  geom_point(data = dots, aes(xj, y, colour = factor(plate)), size = 1.5, alpha = 0.85) +
  geom_point(data = means, aes(x, y, fill = factor(plate)), shape = 23, size = 3.2, colour = INK, stroke = 0.6) +
  facet_wrap(~panel, scales = "free_y", ncol = 4) +
  scale_x_continuous(breaks = rec_pos$x, labels = rec_pos$rec_lab,
                     sec.axis = dup_axis(breaks = c(10, 20), labels = c("N2", "RM2209"), name = NULL)) +
  scale_colour_manual(values = plate_cols, name = "Plate") + scale_fill_manual(values = plate_cols, name = "Plate") +
  labs(title = "N2 vs RM2209",
       caption = "One column per recording (P = plate, R = ring); dots = worms (per-recording panels: one dot per recording); diamonds = recording means; grey violin = all worms of a strain.\nEstimates from mixed models with plate and ring random effects; worms weighted by tracked time.",
       x = NULL, y = NULL) +
  theme_qc(10) + theme(strip.text = element_text(size = 8.5, face = "plain"), axis.text.x = element_text(angle = 90, vjust = 0.5, size = 6.5),
                       axis.text.x.top = element_text(angle = 0, size = 10, face = "bold", colour = INK),
                       plot.caption = element_text(colour = INK_2, hjust = 0), panel.grid.major.x = element_blank())
save_plot(p, 4, "plots", "genotype_violins.png", width = 17, height = 10)

# ---- spread per recording ------------------------------------------------------------------------------------------------
wsd <- function(y, w) { m <- weighted.mean(y, w); sqrt(sum(w * (y - m)^2) / sum(w)) }
spread <- dots[!is.na(worm_id), .(sd = wsd(y, weight), n = .N), by = .(recording_id, panel, plate, ring)]
spread <- merge(spread, key[, .(recording_id, genotype)], by = "recording_id")
p2 <- ggplot(spread, aes(factor(plate), sd)) +
  geom_point(aes(colour = genotype, shape = factor(ring)), size = 3, position = position_dodge(width = 0.5)) +
  facet_wrap(~panel, scales = "free_y", ncol = 3, labeller = labeller(panel = function(x) sub("\n.*", "", x))) +
  scale_colour_manual(values = PAL_GENOTYPE) + scale_shape_manual(values = c(`1` = 16, `2` = 15, `3` = 17), name = "Ring") +
  labs(title = "Spread of worms within each recording", subtitle = "Standard deviation across the worms of one ring (tracked-time weighted)",
       x = "Plate (round)", y = "SD within recording", colour = NULL) +
  theme_qc(10)
save_plot(p2, 4, "plots", "spread_by_recording.png", width = 13, height = 7.5)

# ---- GENOTYPE_REPORT.md ------------------------------------------------------------------------------------------------
fmt_tbl <- function(df) { df <- as.data.frame(df)
  c(paste0("| ", paste(names(df), collapse = " | "), " |"), paste0("|", strrep("---|", ncol(df))),
    apply(df, 1, function(r) paste0("| ", paste(ifelse(is.na(r), "-", trimws(r)), collapse = " | "), " |"))) }
pct <- function(x) ifelse(is.na(x), "-", sprintf("%.0f%%", 100 * x))
res <- stats[, .(metric = label, N2 = format(signif(mean_N2, 3), drop0trailing = TRUE), RM2209 = format(signif(mean_RM2209, 3), drop0trailing = TRUE),
                 `difference [95% CI]` = sprintf("%s [%s, %s]", signif(estimate_RM2209_minus_N2, 2), signif(ci_low, 2), signif(ci_high, 2)),
                 p = signif(p_model, 2), `p (Holm)` = signif(p_model_holm, 2), `p (t-test on recording means)` = signif(p_recording_means_ttest, 2))]
zero_lvl <- function(sp, sr, sing) { z <- c(if (!is.na(sp) && sp < 0.005) "plates", if (!is.na(sr) && sr < 0.005) "rings")
  if (!sing) "" else if (length(z)) paste("singular: no detectable variation between", paste(z, collapse = " or ")) else "singular: a variance is ~0" }
vs <- stats[, .(metric = label, `between plates` = pct(share_plates), `between rings on a plate` = pct(share_rings),
                `between worms in a ring` = pct(share_within_ring), `model fit flag` = mapply(zero_lvl, share_plates, share_rings, singular_fit))]
spd <- stats[metric == "speed_1s_um_s"]
md <- c(
  "# Step 4 - Genotype comparison report", "",
  sprintf("Generated %s by `scripts/4_genotype_compare.R`. %d worms (QC pass, tracked >= %d s) from %d recordings: %d N2 rings and %d RM2209 rings on %d plates.",
          format(Sys.time(), "%Y-%m-%d %H:%M"), nrow(ws), CFG$stats$min_worm_duration_s, nrow(key), sum(key$genotype == "N2"),
          sum(key$genotype == "RM2209"), uniqueN(key$plate)), "",
  "## Results",
  fmt_tbl(res), "",
  "How to read this table:",
  "- **N2, RM2209**: the plain average for each strain, taken over recording means (each ring counts once).",
  sprintf("- **difference [95%% CI]**: RM2209 minus N2, as estimated by the mixed model below. It can differ slightly from subtracting the two columns, because the model weights worms by tracked time and adjusts for plate. In brackets is the **95%% confidence interval**: the range of true differences that are consistent with these data. If it does not include 0, p < 0.05. Example: speed %s [%s, %s] means RM2209 is slower than N2 by somewhere between %s and %s um/s.",
          signif(spd$estimate_RM2209_minus_N2, 2), signif(spd$ci_low, 2), signif(spd$ci_high, 2), signif(-spd$ci_high, 2), signif(-spd$ci_low, 2)),
  "- **p**: from the mixed model; the chance of a difference at least this large if the strains were truly the same.",
  "- **p (Holm)**: p corrected for testing all metrics in this table at once.",
  "- **p (t-test on recording means)**: a deliberately simple cross-check, described below.", "",
  "## How the comparison is made",
  "- The 5 worms in one ring share that ring's conditions, and the 3 rings of a plate share the plate, so worms are not independent. Each metric is fitted with a linear mixed model: `metric ~ strain + (1 | plate) + (1 | ring within plate)`. The two random terms let every plate and every ring have its own baseline; the strain difference is then judged against how much rings differ from each other, not against the number of worms.",
  "- Each worm is weighted by its tracked time / 300 s, so a worm whose track was split into two identities does not count as two worms.",
  "- Per-recording metrics (the last two rows) have one value per ring and use `metric ~ strain + (1 | plate)`.",
  "- p (Holm) corrects for testing several metrics. If one metric (e.g. speed) was the planned primary outcome, its unadjusted p is the relevant one.",
  "- The t-test on recording means is the simplest analysis that is certainly independent (one number per ring); it should agree in direction with the model.", "",
  "## Where the variation sits",
  "After the strain difference is accounted for, worms still differ from each other. The model splits that leftover variation (variance) into three parts. Each row adds up to 100%.",
  "- **between plates**: whole plates differ. All 3 rings on a plate were imaged in the same round, so this captures round, day and plate effects.",
  "- **between rings on a plate**: one ring differs from the others on its plate, beyond its strain. This captures ring-level conditions, such as the food patch or the 5 worms that happened to be picked.",
  "- **between worms in a ring**: the 5 worms of one ring differ from each other. This is individual variation plus measurement noise.", "",
  fmt_tbl(vs), "",
  "**How to read it.**",
  sprintf("- Example: for speed, %s of the leftover variation is between plates, %s between rings and %s between worms. So a worm's speed depends substantially on which plate and ring it was on, not only on the worm itself.", pct(spd$share_plates), pct(spd$share_rings), pct(spd$share_within_ring)),
  "- **Why it matters.** The larger the plate and ring shares, the more the 5 worms of a ring behave like one measurement rather than five. The real sample size then sits closer to the number of rings (14) than to the number of worms. The model already accounts for this: its confidence intervals and p-values are based on the variation between rings. The `df` column of `genotype_stats.csv` shows this: for most worm metrics it is about 8, not about 80.",
  { z <- stats[level == "worm" & df > 2 * n_recordings]
    if (nrow(z)) sprintf("- **Exception: %s** (df = %s). Here the model found no plate or ring variation, so it treats the worms as independent. Its p = %s is therefore the least conservative in the table; the t-test on recording means (p = %s) is the safer reading.",
                         paste(z$label, collapse = "; "), paste(round(z$df), collapse = "; "), paste(signif(z$p_model, 2), collapse = "; "), paste(signif(z$p_recording_means_ttest, 2), collapse = "; ")) else character(0) },
  "- **A large plate share** (e.g. body length) means the rounds differ. This is worth checking against the metadata: imaging day, worm age, temperature.",
  "- **Per-recording metrics** (the last two rows) have one value per ring. They have no within-ring part, so ring-to-ring variation fills the rest.",
  "- **Treat the shares as rough.** They come from only 5 plates and 14 rings, so a share of 0% or 30% could easily come out differently in a repeat experiment.",
  "- **Model fit flag (`singular_fit` in the CSV).** Sometimes the model estimates one of these variances as exactly zero. This is called a *singular fit*. It means the data show no detectable extra variation at that level, beyond what the other levels already explain. With only 5 plates, this is common and is not an error. The strain estimate is still valid; the model simply treats that level as having no effect.", "",
  "**Columns of `genotype_stats.csv`:** `metric`, `label` (name); `level` (`worm` = one value per worm, `recording` = one value per ring); `n_worms`, `n_recordings`; `mean_N2`, `mean_RM2209` (averages of recording means); `estimate_RM2209_minus_N2`, `ci_low`, `ci_high` (model difference and its 95% confidence interval); `p_model`, `p_model_holm`, `p_recording_means_ttest` (as in the Results table); `df` (degrees of freedom used for the test, Satterthwaite method); `singular_fit` (see above); `share_plates`, `share_rings`, `share_within_ring` (variance shares as fractions, 0–1).", "",
  "`plots/genotype_violins.png`: one column of dots per recording (P = plate, R = ring), dot colour = plate, diamond = recording mean. `plots/spread_by_recording.png`: spread of worms within each ring, by plate and ring.", "",
  "## Caveats",
  sprintf("- Only %d RM2209 recordings: power to detect strain differences is limited, and confidence intervals are wide.", sum(key$genotype == "RM2209")),
  "- Behaviour is only measured while a worm is tracked on its own; time in clumps (more common in RM2209 rings) contributes no speed or reversal data.",
  "- WormLab's forward/reverse fractions are not used: head and tail are often swapped. Speed is centroid displacement over 1 s windows.", "")
writeLines(md, out_path(4, "GENOTYPE_REPORT.md"))

print(sig3(stats)[, .(metric, n_worms, n_recordings, mean_N2, mean_RM2209, estimate_RM2209_minus_N2, p_model, p_model_holm, p_recording_means_ttest)])
log_msg("4 done")
