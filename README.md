# N2 vs RM2209 WormLab tracking

These are C. elegans locomotion recordings: 5 plates (= rounds) × 3 rings, with 5 worms per ring.
- Day 1 = plates 1–2; Day 2 = plates 3–5.
- Ring 2 holds RM2209 (*ric-8(md1909)*); rings 1 and 3 hold N2.
- Plate 5, ring 3 has no data yet.

## Folders

The pipeline (`scripts/`, `output/`, this README) sits in `espaulding_001.wormlab/`. The raw `WORMLAB_*` folders sit one level up, in the experiment folder. The scripts find them in either place.

| Folder | Contents |
|---|---|
| `WORMLAB_DATA_FILES/` | Raw WormLab CSV exports, `ROUND_x/RING_y/` (**read-only**) |
| `WORMLAB_METADATA/` | Sample sheets and conditions (xlsx) |
| `WORMLAB_PROJECT_FILES/` | WormLab projects; only the settings in the `.wpr` files are read |
| `WORMLAB_VIDEO_FILES/`, `WORMLAB_SCALE_IMAGES/` | Videos and scale images (not read by the pipeline) |
| `scripts/` | The pipeline: 4 R scripts, `config.yml` (all settings), `R/` (helpers) |
| `output/` | One folder per script, with the same name. Each opens with a short `*_REPORT.md`. |

## Run it

From this folder (`espaulding_001.wormlab/`):

```
Rscript scripts/run_all.R        # all 4 steps, ~15 min (step 1 reads every file from the share)
Rscript scripts/run_all.R 2      # from step 2 on, ~3 min (e.g. after changing repair settings)
```

The raw data are never modified. Each run writes a log to `output/logs/`. `output/_cache/` holds machine-only data passed between steps; it is not meant for review.

## The 4 steps

**Start each step's folder by reading its report.**

| Step | Reads | What it does | Writes (`output/<step>/`) |
|---|---|---|---|
| **1 · `1_ingest.R`** | raw CSVs, metadata sheets, `.wpr` settings | Uses each ring's hand-repaired re-export if there is one; checks every file name; builds one row per recording from all the metadata and logs any disagreements; reads every CSV layout; summarises the raw WormLab tracks | `INGEST_REPORT.md`, `recordings.csv`, `rename_files.csv` (each badly named file → suggested name) |
| **2 · `2_track_repair.R`** | step 1 | Re-joins fragmented tracks into worms (below); detects touching, crossing and clumping; lists every event to check while repairing tracks in WormLab | `REPAIR_REPORT.md`, `review_queue.csv` (the work list), `track_mapping.csv` (WormLab track → worm), `plots/<recording>.png` |
| **3 · `3_build_dataset.R`** | steps 1–2 | Builds the analysis tables; applies worm QC (≥ 30 s, coverage, normal size); counts worms against the known 5 per ring; summarises contact | `DATASET_REPORT.md`, `worms_frames.csv.gz`, `worms_summary.csv`, `recordings_summary.csv`, `contacts.csv`, `posture_frames.csv.gz`, `plots/` |
| **4 · `4_genotype_compare.R`** | step 3 | Compares N2 vs RM2209 per metric with a mixed model, so the 5 worms of a ring and the rings of a plate are not treated as independent | `GENOTYPE_REPORT.md`, `genotype_stats.csv`, `plots/genotype_violins.png`, `plots/spread_by_recording.png` |

**For analysis, use `3_build_dataset/worms_frames.csv.gz`.** It has one row per worm per frame. Keep rows where `worm_qc_pass` and `frame_qc_ok` are TRUE.

## How track repair works (short version)

WormLab loses a worm when it touches another worm, leaves the frame edge, or is mis-detected, and then starts a new track. Step 2 decides which fragments belong to the same worm.

1. **Rules.** Tracks are cut at impossible jumps. Each fragment is classed as worm, clump (2+ worms seen as one) or debris.
2. **Scoring.** Every possible re-join within a few seconds and within reach is scored by a simple statistical model: a logistic regression on distance, direction, speed and body size, plus context such as edge, turning and crowding.
3. **Training without human labels.** The model learns from WormLab's own long, unbroken tracks. Gaps are cut into them, so the right answer is known.
4. **Testing.** It is tested on recordings it was not trained on, and compared against a simple nearest-position rule.
5. **Linking.** Links are chosen one-to-one. Each link carries a **confidence**: its estimated probability of being right, given the competing options.

`2_track_repair/REPAIR_REPORT.md` explains:
- the model's exact form and weights
- its training data and key assumption
- its test results
- its limits

## Finishing the repair in WormLab

The automatic repair above is a guide; the final repair is done by hand in WormLab, where direction (head/tail) is also set.

1. Open `output/2_track_repair/review_queue.csv`. It is a work list sorted by recording, then worm, then frame.
2. For each recording, open its WormLab project (`recording_name`). Work through worm W01's rows in frame order, then W02, and so on. At each row, go to `frame_lost` / `frame_found`, answer `what_to_check`, and fix the track if needed. A crossing is listed under both of its worms. `(from clump)` after a worm ID means WormLab first saw that worm coming out of a clump, so who it was before is unknown.
3. Add direction to the tracks.
4. Re-export all data into `WORMLAB_DATA_FILES/` with a `repair` suffix, in the file names (e.g. `..._Area_repair.csv`) or the folder name (e.g. `RING_ONE_REPAIR/`).
5. Run `Rscript scripts/run_all.R`. Step 1 uses the repaired files for every ring that has them and ignores that ring's original export. `recordings.csv` (`data_version`) and `INGEST_REPORT.md` say which recordings are repaired.

The exact names WormLab gives the re-export are not known yet. Check `INGEST_REPORT.md` after the first repaired run; if a ring is not recognised as repaired, the matching rule is `paths.repair_pattern` in `config.yml`. Forward/reverse metrics are still excluded until the repaired data with corrected direction have been checked.

## File names

`1_ingest/rename_files.csv` lists every file whose name is not in the standard form, with a suggested name and the reason. Renaming is optional: the pipeline reads both forms and never renames raw data.

## Caveats

- The sample sheet `Date` is the L4 plating date, not the imaging date.
- WormLab often swaps head and tail, so its forward/reverse fractions are not used. Speed is measured from centroid displacement over 1 s.
