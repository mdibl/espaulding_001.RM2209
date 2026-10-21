# Step 2 - Track repair report

Generated 2026-10-21 15:16 by `scripts/2_track_repair.R`. Settings: `scripts/config.yml` (sections `repair`, `link_model`, `contact`). Model code: `scripts/R/utils_linkmodel.R`.

## Summary
- 222 WormLab tracks became 222 fragments: 75 debris, 31 clumps (2+ touching worms detected as one object), 116 worm fragments.
- 22 links re-joined worm fragments, giving 94 worm identities for 14 recordings x 5 worms = 70 real worms.
- `review_queue.csv` lists 109 items (109 pending): 58 crossing, 25 unlinked fragment, 4 small object, 20 edge reentry, 2 gap link.
- On held-out recordings the link model picked the right continuation 99.7% of the time; the simple nearest-position rule 99.7%. The model is not more accurate than common sense at *choosing*; what it adds is a calibrated confidence for each call, which decides what goes to the top of the review queue.

## 1. What the repair does
Rules (fixed thresholds in `config.yml`, no learning):
1. **Cut** each WormLab track where its centroid jumps > 250 um in one frame or its area suddenly changes by > 50% (another worm merging or leaving).
2. **Classify** each fragment: *debris* (< 14 frames and moving < 100 um, or impossible size), *clump* (area or length > 1.6x the recording's typical single worm), otherwise *worm*.
3. **Candidates**: fragment B is a candidate continuation of fragment A if B starts 1-70 frames (5 s) after A ends - up to 420 frames if both are at the frame edge - and within reach (300 um + 400 um/s x gap).

Learned (the link model, sections 2-6):
4. **Score** every candidate with the probability that it is the same worm.
5. **Choose** links one-to-one across the whole recording so the total probability is highest (Hungarian algorithm), never linking two fragments that overlap in time, and only if the probability is at least 0.2.
6. **Clumps and crossings**: match worms going into and out of clumps on body size; for every crossing, estimate whether the two worms kept their identities.

## 2. Why a model
Fixed rules have to guess how much each cue matters - e.g. how far a worm can plausibly move during a 3 s gap, or whether body size or position should win when they disagree - and the right answer changes near the frame edge (only part of the body is visible) or during a turn (position is hard to predict). Instead of guessing, the weights are fitted to cases where the right answer is known, and the result is a probability that can be checked against held-out data.

## 3. What the model is
Two **logistic regressions** - the same kind of model as a standard dose-response or presence/absence fit, not a neural network. Each one adds up a few measured differences, each multiplied by a fitted weight, and converts the sum into a probability between 0 and 1. A small ridge penalty (shrinking weights towards 0) is used because clean training data separate the classes almost perfectly, which would otherwise make the weights unstable.

- **Motion model** (gaps up to 5 s, or 30 s at the frame edge): `p = logistic( b0 + b1*distance + b2*gap + b3*direction change + b4*speed change + b5*length diff + b6*area diff + b7*width diff + b8*edge + b9*turning + b10*omega + b11*crowding + distance x (gap, edge, turning, crowding) )`
- **Identity model** (clumps and long gaps, where position is no longer informative): body length, area and width differences, gap length, and size x gap.

What is measured (all from the 1 s of track either side of the break; 3 s, 1 s away from the clump, for the identity model):

| feature | measures |
|---|---|
| f_logdist | log(1 + distance in um between B's first position and A's velocity-extrapolated position) |
| f_loggap | log(gap in frames between A's last and B's first frame) |
| f_heading | direction change between A's last 1 s of motion and B's first 1 s (0 = same, 1 = opposite; 0.5 if either is barely moving) |
| f_speedratio | |log speed ratio| between A's last 1 s and B's first 1 s |
| f_dlen | |log ratio| of median body length (A's last 1 s vs B's first 1 s) |
| f_darea | |log ratio| of median body area |
| f_dwidth | |log ratio| of median body width |
| f_edge | log(1 + distance of A's end from the frame edge, um) |
| f_turn | how sharply A was turning in its last 1 s (radians) |
| f_omega | A was in an omega bend in its last 1 s |
| f_crowd | number of other worms within contact.crowd_radius_um of A's end |

Fitted weights, per 1 standard deviation of each measure (comparable across measures). Negative = makes a link less likely. Largest first:

| motion_model | weight |
|---|---|
| distance x edge distance | -3.73 |
| distance from predicted position | -2.87 |
| body width difference | -1.61 |
| gap length | 1.23 |
| distance x worms nearby | -0.96 |
| change of direction | -0.62 |
| body area difference | -0.58 |
| other worms nearby | -0.55 |
| distance x turning | 0.29 |
| distance from frame edge | 0.26 |
| distance x gap | 0.19 |
| omega bend before the break | 0.14 |
| change of speed | -0.13 |
| turning before the break | -0.06 |
| body length difference | -0.01 |

How to read the top motion terms: the further fragment B starts from where A was heading, the less likely the link (distance -2.87). The distance x edge-distance term (-3.73) means distance counts more when the break happens far from the frame edge, i.e. near the edge larger jumps are tolerated, because only part of the worm is visible there.

| identity_model | weight |
|---|---|
| body width difference | -2.84 |
| body area difference | -2.80 |
| body length difference | -1.69 |
| length difference x gap | 1.55 |
| area difference x gap | 0.66 |
| gap length | -0.19 |

## 4. Where the training answers come from
- **No human labels.** WormLab follows most worms without a break for long stretches. 92 such tracks (each at least 40 s long) are taken as ground truth.
- **Artificial breaks.** In each track up to 30 points are chosen and a gap of 1 to 70 frames is cut out (up to 420 near the edge). The piece after the gap is the right answer. Points near the frame edge, in turns or omega bends, or with another worm within 1 mm are 4x more likely to be chosen, because that is where real breaks happen: 1425 of 2426 breaks were at such places.
- **Wrong answers.** Every other worm visible at the moment the gap ends, and within reach, is a wrong candidate (529 in total). For the identity model, the same worm 5-200 s later is the right answer and every other worm at that time is wrong (640 tests).
- **Key assumption:** WormLab's unbroken tracks are correct. If WormLab silently swapped two worms inside a track, the model learned from that mistake. The crossing check (section 6) and the human review are the safeguards.

## 5. How it was tested
The model was fitted on 8 recordings and tested on the other 6 (split within each strain), so every test break comes from recordings it never saw. The final model used on the data was then refitted on all recordings. The nearest-position rule (pick the candidate closest to where the worm was heading) is shown as a common-sense baseline.

| situation | breaks | model_correct_pct | nearest_rule_correct_pct |
|---|---|---|---|
| all held-out breaks | 1065 | 99.7 | 99.7 |
| hard: near edge / turning / other worm close | 674 | 99.6 | 99.6 |
| easy | 391 | 100.0 | 100.0 |

| situation | tests | model_correct_pct | closest_size_rule_correct_pct |
|---|---|---|---|
| held-out long-gap identity tests | 270 | 62.2 | 60.7 |

Does the confidence mean what it says? Held-out links grouped by their confidence (motion model):

| confidence | links | mean_confidence | fraction_correct |
|---|---|---|---|
| [0,0.5) | 2 | 0.425 | 1.000 |
| [0.5,0.7) | 16 | 0.581 | 0.938 |
| [0.7,0.8) | 19 | 0.759 | 1.000 |
| [0.8,0.9) | 32 | 0.866 | 0.969 |
| [0.9,0.95) | 39 | 0.926 | 1.000 |
| [0.95,0.99) | 55 | 0.973 | 1.000 |
| [0.99,1] | 902 | 1.000 | 0.999 |

**Reading this:** for short gaps both the model and the simple rule are almost always right; the model's advantage is that it says *how sure* it is, which drives the review queue. For clumps and long gaps, body size separates same-strain worms only weakly (see the identity row), so those links are rarely made and appear in the review queue as unlinked fragments.

## 6. How it is used on the real data
- **Confidence of a link** = its probability / (its probability + probabilities of all competing candidates for the same end or start + 7.8e-05 for 'none of them'). With no competitor and a high probability it is close to 1; two similar candidates give about 0.5 each.
- **Clumps**: every way of matching worms in to worms out (including 'left unseen') is weighed by the identity model; a link's confidence is the share of the total weight held by matchings that contain it.
- **Crossings**: when two worms cross and WormLab keeps both tracks, the before/after ends are scored both ways; confidence = probability the identities were kept. Swaps are never changed automatically.
- **Simple-rule check**: `agrees_with_simple_rule` in the review queue says whether the nearest-position rule (links) or closest-body-size rule (clumps, unlinked fragments) would have made the same call. 3 of 22 applied links disagree: D1_R01_RG3_6.s1_to_9.s1, D1_R01_RG3_11.s1_to_18.s1, D1_R01_RG3_17.s1_to_19.s1.

## 7. Limits - when not to trust it
- Artificial breaks in clean tracks are easier than real ones, which happen at collisions and edges. Expect real accuracy to be somewhat lower than the test table, especially for edge re-entries with long gaps (beyond most training gaps).
- Body size barely tells same-strain worms apart, so identity after a long clump is genuinely uncertain. Those cases are left unlinked rather than guessed.
- Crossing confidence uses only the positions just before and after the crossing, not WormLab's continuous tracking through it, so it is pessimistic for long crossings.
- Debris / clump classes are threshold rules; `small_object` items in the queue are worm-sized-but-small detections that were excluded.

## 8. Results per recording
| recording_id | tracks | fragments | debris | clumps | links | identities | lowest_conf | review_items | pending |
|---|---|---|---|---|---|---|---|---|---|
| D1_R01_RG1 | 8 | 8 | 0 | 0 | 3 | 5 | 0.48 | 5 | 5 |
| D1_R01_RG2 | 9 | 9 | 0 | 2 | 0 | 7 | - | 9 | 9 |
| D1_R01_RG3 | 20 | 20 | 0 | 0 | 11 | 9 | 0.15 | 18 | 18 |
| D1_R02_RG1 | 9 | 9 | 0 | 2 | 2 | 5 | 0.54 | 7 | 7 |
| D1_R02_RG2 | 9 | 9 | 0 | 4 | 0 | 5 | - | 1 | 1 |
| D1_R02_RG3 | 12 | 12 | 0 | 0 | 2 | 10 | 1.00 | 14 | 14 |
| D2_R03_RG1 | 6 | 6 | 0 | 0 | 0 | 6 | - | 8 | 8 |
| D2_R03_RG2 | 69 | 69 | 42 | 21 | 1 | 5 | 1.00 | 2 | 2 |
| D2_R03_RG3 | 5 | 5 | 0 | 0 | 0 | 5 | - | 5 | 5 |
| D2_R04_RG1 | 37 | 37 | 31 | 0 | 0 | 6 | - | 7 | 7 |
| D2_R04_RG2 | 7 | 7 | 0 | 1 | 0 | 6 | - | 4 | 4 |
| D2_R04_RG3 | 10 | 10 | 0 | 0 | 1 | 9 | 1.00 | 7 | 7 |
| D2_R05_RG1 | 12 | 12 | 1 | 1 | 0 | 10 | - | 15 | 15 |
| D2_R05_RG2 | 9 | 9 | 1 | 0 | 2 | 6 | 1.00 | 7 | 7 |

## 9. How to review
1. Open `review_queue.csv` (lowest confidence first). Each row gives the video file, frames, times and pixel positions (x,y from the top-left of the video) of the event, and `what_to_check`. The full-frame plots in `plots/` show every track and link.
2. For anything you check, add a row to `scripts/review_decisions.csv`: `review_id`, `decision` (accept / reject / relink / swap / keep), `link_to` (for relink: the fragment id, e.g. 7.s1, from `track_mapping.csv`), `note`.
3. Rerun from this step: `Rscript scripts/run_all.R 2`. Reviewed items show `status = reviewed`; accepted and relinked links get confidence 1.

### Columns of `review_queue.csv`
| column | meaning |
|---|---|
| `review_id` | Stable ID for this item. Copy it into `scripts/review_decisions.csv`. |
| `status` | `pending` or `reviewed` (a decision exists in `review_decisions.csv`). |
| `confidence` | The model's estimated probability that the call is right (section 6). **Blank = not scored**: a crossing where one track starts or ends inside it, an unlinked fragment with no earlier fragment free to continue it, or a small object (a size rule, not a link). Blank rows are listed first. |
| `event_type` | `edge_reentry` (worm left the frame and came back), `gap_link` (track lost and found again inside the frame), `clump_link` (worm matched across a clump), `unlinked_fragment` (new identity mid-recording, not linked), `crossing` (two tracked worms crossed), `small_object` (too small to be a whole worm), `manual` (a link you made with `relink`). |
| `recording_id`, `video_file` | Which recording, and the video to open. |
| `worm_id` | Worm identity (or identities) involved after repair. |
| `tracks` | WormLab track numbers: `t3 -> t8` = track 3 was linked to track 8; `t2 & t5` = tracks 2 and 5 crossed. |
| `frame_lost`, `frame_found` | Frame where the worm was lost and where it was found again. For a crossing: the first and last frame of the overlap. |
| `time_lost_s`, `time_found_s` | The same as video time in seconds, for scrubbing the video. |
| `lost_at_px`, `found_at_px` | x,y in video pixels from the top-left corner, where the worm was lost and found. |
| `best_alternative` | The strongest competing answer, with its confidence in brackets. For a link: the other fragment it could have been linked to (e.g. `7.s1 (0.55)`). For a crossing: `identities swapped`. If this number is close to `confidence`, the call is close. Blank = no competitor. |
| `agrees_with_simple_rule` | Whether a simple rule would make the same call as the model. For links, the rule is *nearest position*; for clump links and unlinked fragments, it is *closest body size*. `FALSE` marks where the model departs from common sense, so check those first. Blank = no simple rule applies (crossings, small objects). |
| `what_to_check` | The question to answer in the video, in plain words. |
| `decision`, `link_to`, `note` | Copied back from `scripts/review_decisions.csv` once you have reviewed the item. |

