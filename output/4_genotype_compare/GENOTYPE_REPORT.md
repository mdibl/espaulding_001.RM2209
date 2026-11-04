# Step 4 - Genotype comparison report

Generated 2026-11-04 12:37 by `scripts/4_genotype_compare.R`. 85 worms (QC pass, tracked >= 30 s) from 14 recordings: 9 N2 rings and 5 RM2209 rings on 5 plates.

## Results
| metric | N2 | RM2209 | difference [95% CI] | p | p (Holm) | p (t-test on recording means) |
|---|---|---|---|---|---|---|
| Speed (um/s, 1 s windows) | 139 | 53.8 | -80 [-140, -23] | 0.012 | 0.092 | 0.0055 |
| Reversals per min | 5.18 | 7.08 | 1.9 [-0.8, 4.6] | 0.150 | 0.580 | 0.0700 |
| Omega bends per min | 0.568 | 0.719 | 0.17 [-0.48, 0.83] | 0.560 | 1.000 | 0.6400 |
| Fraction of time idle | 0.0187 | 0.0182 | 0.0014 [-0.022, 0.025] | 0.900 | 1.000 | 0.9600 |
| Body length (um) | 987 | 935 | -50 [-110, 5.7] | 0.072 | 0.360 | 0.1000 |
| Fraction of tracked time touching another worm | 0.0482 | 0.116 | 0.06 [0.003, 0.12] | 0.039 | 0.280 | 0.1600 |
| % worm-time touching (per recording) | 4.2 | 7.24 | 3 [-1.3, 7.4] | 0.150 | 0.580 | 0.2200 |
| % worm-time clumped (per recording) | 3.49 | 17.4 | 14 [0.58, 27] | 0.043 | 0.280 | 0.0660 |

How to read this table:
- **N2, RM2209**: the plain average for each strain, taken over recording means (each ring counts once).
- **difference [95% CI]**: RM2209 minus N2, as estimated by the mixed model below. It can differ slightly from subtracting the two columns, because the model weights worms by tracked time and adjusts for plate. In brackets is the **95% confidence interval**: the range of true differences that are consistent with these data. If it does not include 0, p < 0.05. Example: speed -80 [-140, -23] means RM2209 is slower than N2 by somewhere between 23 and 140 um/s.
- **p**: from the mixed model; the chance of a difference at least this large if the strains were truly the same.
- **p (Holm)**: p corrected for testing all metrics in this table at once.
- **p (t-test on recording means)**: a deliberately simple cross-check, described below.

## How the comparison is made
- The 5 worms in one ring share that ring's conditions, and the 3 rings of a plate share the plate, so worms are not independent. Each metric is fitted with a linear mixed model: `metric ~ strain + (1 | plate) + (1 | ring within plate)`. The two random terms let every plate and every ring have its own baseline; the strain difference is then judged against how much rings differ from each other, not against the number of worms.
- Each worm is weighted by its tracked time / 300 s, so a worm whose track was split into two identities does not count as two worms.
- Per-recording metrics (the last two rows) have one value per ring and use `metric ~ strain + (1 | plate)`.
- p (Holm) corrects for testing several metrics. If one metric (e.g. speed) was the planned primary outcome, its unadjusted p is the relevant one.
- The t-test on recording means is the simplest analysis that is certainly independent (one number per ring); it should agree in direction with the model.

## Where the variation sits
After the strain difference is accounted for, worms still differ from each other. The model splits that leftover variation (variance) into three parts. Each row adds up to 100%.
- **between plates**: whole plates differ. All 3 rings on a plate were imaged in the same round, so this captures round, day and plate effects.
- **between rings on a plate**: one ring differs from the others on its plate, beyond its strain. This captures ring-level conditions, such as the food patch or the 5 worms that happened to be picked.
- **between worms in a ring**: the 5 worms of one ring differ from each other. This is individual variation plus measurement noise.

| metric | between plates | between rings on a plate | between worms in a ring | model fit flag |
|---|---|---|---|---|
| Speed (um/s, 1 s windows) | 27% | 25% | 49% |  |
| Reversals per min | 2% | 26% | 72% |  |
| Omega bends per min | 17% | 40% | 43% |  |
| Fraction of time idle | 0% | 30% | 70% | singular: no detectable variation between plates |
| Body length (um) | 46% | 33% | 21% |  |
| Fraction of tracked time touching another worm | 0% | 0% | 100% | singular: no detectable variation between plates or rings |
| % worm-time touching (per recording) | 0% | 100% | - | singular: no detectable variation between plates |
| % worm-time clumped (per recording) | 2% | 98% | - |  |

**How to read it.**
- Example: for speed, 27% of the leftover variation is between plates, 25% between rings and 49% between worms. So a worm's speed depends substantially on which plate and ring it was on, not only on the worm itself.
- **Why it matters.** The larger the plate and ring shares, the more the 5 worms of a ring behave like one measurement rather than five. The real sample size then sits closer to the number of rings (14) than to the number of worms. The model already accounts for this: its confidence intervals and p-values are based on the variation between rings. The `df` column of `genotype_stats.csv` shows this: for most worm metrics it is about 8, not about 80.
- **Exception: Fraction of tracked time touching another worm** (df = 83). Here the model found no plate or ring variation, so it treats the worms as independent. Its p = 0.039 is therefore the least conservative in the table; the t-test on recording means (p = 0.16) is the safer reading.
- **A large plate share** (e.g. body length) means the rounds differ. This is worth checking against the metadata: imaging day, worm age, temperature.
- **Per-recording metrics** (the last two rows) have one value per ring. They have no within-ring part, so ring-to-ring variation fills the rest.
- **Treat the shares as rough.** They come from only 5 plates and 14 rings, so a share of 0% or 30% could easily come out differently in a repeat experiment.
- **Model fit flag (`singular_fit` in the CSV).** Sometimes the model estimates one of these variances as exactly zero. This is called a *singular fit*. It means the data show no detectable extra variation at that level, beyond what the other levels already explain. With only 5 plates, this is common and is not an error. The strain estimate is still valid; the model simply treats that level as having no effect.

**Columns of `genotype_stats.csv`:** `metric`, `label` (name); `level` (`worm` = one value per worm, `recording` = one value per ring); `n_worms`, `n_recordings`; `mean_N2`, `mean_RM2209` (averages of recording means); `estimate_RM2209_minus_N2`, `ci_low`, `ci_high` (model difference and its 95% confidence interval); `p_model`, `p_model_holm`, `p_recording_means_ttest` (as in the Results table); `df` (degrees of freedom used for the test, Satterthwaite method); `singular_fit` (see above); `share_plates`, `share_rings`, `share_within_ring` (variance shares as fractions, 0–1).

`plots/genotype_violins.png`: one column of dots per recording (P = plate, R = ring), dot colour = plate, diamond = recording mean. `plots/spread_by_recording.png`: spread of worms within each ring, by plate and ring.

## Caveats
- Only 5 RM2209 recordings: power to detect strain differences is limited, and confidence intervals are wide.
- Behaviour is only measured while a worm is tracked on its own; time in clumps (more common in RM2209 rings) contributes no speed or reversal data.
- WormLab's forward/reverse fractions are not used: head and tail are often swapped. Speed is centroid displacement over 1 s windows.

