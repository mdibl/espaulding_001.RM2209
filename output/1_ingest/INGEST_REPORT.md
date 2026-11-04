# Step 1 - Ingest report

Generated 2026-11-04 12:36 by `scripts/1_ingest.R`.

## Data
- 14 of 15 recordings have exported data; missing: D2_R05_RG3.
- All recordings use the original WormLab exports (no hand-repaired re-export with a `repair` suffix found yet).
- 918 data files read (18 per-ring metrics + 3 per-track files per worm track). All metric files agree on which frames each track is present in.
- 14 fps, 4200-4201 frames (300 s) per recording. Pixel size from each WormLab project (6.54-7.41 um/px) matches the conditions sheet.

## File names
**180 files have non-standard names; `rename_files.csv` lists each one with a suggested name.** Renaming is optional: the pipeline reads both forms and never renames raw data.

Standard form: `BatchExport_KALMANSMOOTHED_<Metric>[Track_<n>].csv` for WormLab's body/shape export (Area, Length, Width, Fit, Wavelength, bending, curvature, omega) and `BatchExport_KALMANSMOOTHED.csv_<Metric>[Track_<n>].csv` for its position/speed export (Position, speeds, Direction, Mobility, Reversal, Pirouette, Center Points, Track Summary). WormLab itself writes the two batches differently, so that difference is not flagged. Videos and projects: `DAYdd_ROUNDdd_RINGdd_...` with single underscores.

| problem | files | recordings |
|---|---|---|
| missing underscore after BatchExport | 80 | D2_R05_RG1, D2_R05_RG2 |
| KALMANSMOOTHING instead of KALMANSMOOTHED | 78 | D1_R01_RG1, D1_R02_RG2, D2_R03_RG3 |
| no '.csv_' in the name, unlike the other files of this WormLab export batch | 17 | D2_R04_RG2 |
| name does not start DAYdd_ROUNDdd_RINGdd_ | 4 | D1_R01_RG1, D2_R03_RG1, D2_R03_RG2, D2_R03_RG3 |
| double underscore | 3 | D2_R03_RG1, D2_R03_RG2, D2_R03_RG3 |
| stray '._' after BatchExport | 1 | D2_R04_RG2 |
| extra underscore in RING_nn | 1 | D1_R01_RG1 |
| second project file for the same recording (keep one) | 1 | D1_R01_RG1 |

Names stored *inside* the exported files cannot be fixed by renaming (they come from the video name used in WormLab):
- video name inside the file in mixed case (`Day01_Round01`): 270 files (D1_R01_RG1, D1_R01_RG2, D1_R01_RG3, D1_R02_RG1, D1_R02_RG2, D1_R02_RG3, D2_R03_RG1, D2_R03_RG2, D2_R03_RG3)
- video name inside the file has a double underscore (`ROUND03__RING`): 240 files (D2_R03_RG1, D2_R03_RG2, D2_R03_RG3)

Content checks passed for every ring (all metrics present; track counts agree across files and with WormLab's Track Summary).

## Metadata
- Samplesheet `Date` is the L4 plating date, one day before imaging, for every recording.
- D1_R01_RG1: multiple .wdf files: DAY01_ROUND01_RING_01_PROJECT.000.wdf | DAY01_ROUND01_RING01_PROJECT.000.wdf
- D1_R01_RG1: acclimation 20 min (typical 5)
- D1_R01_RG3: acclimation 3 min (typical 5)
- D2_R05_RG3: no exported data (folder empty)
- D2_R05_RG3: conditions note: Only had 3 N2 worms
- WormLab detection settings differ between the 14 projects (range across projects; size limits in pixels; 10000 / 0 = limit switched off): UseLengthFitting 0-1; maxArea 6510-11000; maxLength 160-10000; maxWidth 12.4-10000; minArea 20-690; minLength 50-111; minWidth 0-9.39; thresholdLevel 50-85; useIlluminationModel 0-1.

## Raw WormLab tracks (before repair)
Debris-like = shorter than 1 s and moving < 100 um. Jump = centroid moving > 1000 um/s between two frames.

| recording_id | raw_tracks | debris_like | longer_than_60s | longest_s | pct_frames_jump | pct_frames_near_edge |
|---|---|---|---|---|---|---|
| D1_R01_RG1 | 8 | 0 | 6 | 300 | 0.00 | 1.0 |
| D1_R01_RG2 | 9 | 0 | 5 | 300 | 0.07 | 0.0 |
| D1_R01_RG3 | 20 | 0 | 10 | 300 | 0.02 | 6.3 |
| D1_R02_RG1 | 9 | 0 | 6 | 300 | 0.01 | 1.5 |
| D1_R02_RG2 | 9 | 0 | 6 | 300 | 0.00 | 0.0 |
| D1_R02_RG3 | 12 | 0 | 6 | 186 | 0.97 | 2.1 |
| D2_R03_RG1 | 6 | 0 | 5 | 300 | 0.00 | 0.2 |
| D2_R03_RG2 | 69 | 42 | 6 | 300 | 0.02 | 1.2 |
| D2_R03_RG3 | 5 | 0 | 5 | 300 | 0.01 | 0.0 |
| D2_R04_RG1 | 37 | 31 | 5 | 300 | 0.02 | 0.0 |
| D2_R04_RG2 | 7 | 0 | 6 | 300 | 0.01 | 0.0 |
| D2_R04_RG3 | 10 | 0 | 6 | 300 | 0.01 | 0.0 |
| D2_R05_RG1 | 12 | 1 | 7 | 300 | 0.02 | 0.1 |
| D2_R05_RG2 | 9 | 1 | 8 | 300 | 0.00 | 2.1 |

