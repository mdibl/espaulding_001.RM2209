# Step 4 - Genotype comparison report

Generated 2026-10-20 13:15 by `scripts/4_genotype_compare.R`. 85 worms (QC pass, tracked >= 30 s) from 14 recordings: 9 N2 rings and 5 RM2209 rings on 5 plates.

## Results (means are averages of recording means)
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

## How the comparison is made
- The 5 worms in one ring share that ring's conditions, and the 3 rings of a plate share the plate, so worms are not independent. Each metric is fitted with a linear mixed model: `metric ~ strain + (1 | plate) + (1 | ring within plate)`. The two random terms let every plate and every ring have its own baseline; the strain difference is then judged against how much rings differ from each other, not against the number of worms.
- Each worm is weighted by its tracked time / 300 s, so a worm whose track was split into two identities does not count as two worms.
- Per-recording metrics (the last two rows) have one value per ring and use `metric ~ strain + (1 | plate)`.
- p (Holm) corrects for testing several metrics. If one metric (e.g. speed) was the planned primary outcome, its unadjusted p is the relevant one.
- The t-test on recording means is the simplest analysis that is certainly independent (one number per ring); it should agree in direction with the model.

## Where the variation sits
Share of the remaining (non-strain) variation that is between plates, between rings on the same plate, and between worms in the same ring. A large plate or ring share means day/plate conditions matter and per-worm n overstates the evidence.

| metric | between plates | between rings on a plate | between worms in a ring | model fit flag |
|---|---|---|---|---|
| Speed (um/s, 1 s windows) | 27% | 25% | 49% |  |
| Reversals per min | 2% | 26% | 72% |  |
| Omega bends per min | 17% | 40% | 43% |  |
| Fraction of time idle | 0% | 30% | 70% | a variance estimated as ~0 |
| Body length (um) | 46% | 33% | 21% |  |
| Fraction of tracked time touching another worm | 0% | 0% | 100% | a variance estimated as ~0 |
| % worm-time touching (per recording) | 0% | 100% | - | a variance estimated as ~0 |
| % worm-time clumped (per recording) | 2% | 98% | - |  |

`plots/genotype_violins.png`: one column of dots per recording (P = plate, R = ring), dot colour = plate, diamond = recording mean. `plots/spread_by_recording.png`: spread of worms within each ring, by plate and ring.

## Caveats
- Only 5 RM2209 recordings: power to detect strain differences is limited, and confidence intervals are wide.
- Behaviour is only measured while a worm is tracked on its own; time in clumps (more common in RM2209 rings) contributes no speed or reversal data.
- WormLab's forward/reverse fractions are not used: head and tail are often swapped. Speed is centroid displacement over 1 s windows.

