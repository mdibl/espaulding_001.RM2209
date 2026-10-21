# Step 3 - Dataset report

Generated 2026-10-20 13:15 by `scripts/3_build_dataset.R`. 14 of 15 recordings have data; every ring holds 5 worms. P = plate (= round), R = ring.

## Status per recording
| recording | P | R | strain | worms (QC pass) | % time all 5 tracked | % worm-time touching | % worm-time clumped | review pending | lowest confidence | status |
|---|---|---|---|---|---|---|---|---|---|---|
| D1_R01_RG1 | 1 | 1 | N2 | 5 | 91 | 1.9 | 0.0 | 5 | 0.17 | OK |
| D1_R01_RG2 | 1 | 2 | RM2209 | 7 | 16 | 15.0 | 33.6 | 9 | 0.37 | CHECK: 7 identities for 5 worms; all 5 tracked only 16% of the time |
| D1_R01_RG3 | 1 | 3 | N2 | 9 | 59 | 1.6 | 0.0 | 18 | 0.15 | CHECK: 9 identities for 5 worms |
| D1_R02_RG1 | 2 | 1 | N2 | 5 | 23 | 6.3 | 28.6 | 7 | 0.54 | CHECK: all 5 tracked only 23% of the time |
| D1_R02_RG2 | 2 | 2 | RM2209 | 5 | 24 | 4.9 | 22.1 | 1 | - | CHECK: all 5 tracked only 24% of the time |
| D1_R02_RG3 | 2 | 3 | N2 | 5 | 4 | 2.2 | 0.0 | 14 | 0.32 | CHECK: all 5 tracked only 4% of the time |
| D2_R03_RG1 | 3 | 1 | N2 | 6 | 100 | 5.9 | 0.0 | 8 | 0.60 | CHECK: 6 identities for 5 worms |
| D2_R03_RG2 | 3 | 2 | RM2209 | 5 | 34 | 3.7 | 18.4 | 2 | 1.00 | CHECK: all 5 tracked only 34% of the time |
| D2_R03_RG3 | 3 | 3 | N2 | 5 | 100 | 3.6 | 0.0 | 5 | 0.61 | OK |
| D2_R04_RG1 | 4 | 1 | N2 | 6 | 99 | 3.7 | 0.0 | 7 | 0.58 | CHECK: 6 identities for 5 worms |
| D2_R04_RG2 | 4 | 2 | RM2209 | 5 | 0 | 6.8 | 13.1 | 4 | - | CHECK: all 5 tracked only 0% of the time |
| D2_R04_RG3 | 4 | 3 | N2 | 8 | 56 | 1.9 | 0.0 | 7 | 0.37 | CHECK: 8 identities for 5 worms |
| D2_R05_RG1 | 5 | 1 | N2 | 8 | 83 | 10.7 | 2.8 | 15 | 0.39 | CHECK: 8 identities for 5 worms |
| D2_R05_RG2 | 5 | 2 | RM2209 | 6 | 47 | 5.8 | 0.0 | 7 | 0.28 | CHECK: 6 identities for 5 worms; all 5 tracked only 47% of the time |
| D2_R05_RG3 | 5 | 3 | N2 | - | - | - | - | - | - | NO DATA |

## What the numbers mean
- **More than 5 identities** = one worm's track was split into several IDs (usually after a long clump or absence) and could not be re-joined with confidence. They are not extra worms; step 4 weights each identity by its tracked time so a split worm is not counted twice.
- **% time all 5 tracked** = how often every worm is individually visible. The rest of the time some are clumped or out of frame: their data are missing, not wrong.
- **QC**: 85 of 94 identities pass (present >= 30 s, coverage >= 50%, normal size). Failures: 4 much smaller than a worm (likely debris), 5 present too briefly.
- **Frame QC**: `frame_qc_ok` is FALSE for centroid jumps, size outliers and poor WormLab fit; `link_confidence_in` is the confidence of the link that joined that fragment to the worm (empty = start of the worm).

## Contact and clumping (`contacts.csv`)
- Touching = two worms' midlines within 80 um (about one body width); crossing = the midlines intersect; clump = WormLab saw 2+ worms as one object.
- cross: 58 bouts, 562 s in total
- touch: 23 bouts, 19 s in total
- clump: 31 bouts, 937 s in total
- `clumping_over_time.png` shows, per recording, how many of the 5 worms are alone, touching, clumped or not visible at each moment.

## Next steps
1. Check the lowest-confidence items in `2_track_repair/review_queue.csv` against the videos; enter decisions in `scripts/review_decisions.csv` and rerun `Rscript scripts/run_all.R 2`.
2. Recordings with status CHECK have fewer usable worm-minutes; consider whether they should be weighted or excluded in downstream analysis.
3. Strain comparison: `4_genotype_compare/GENOTYPE_REPORT.md`.

