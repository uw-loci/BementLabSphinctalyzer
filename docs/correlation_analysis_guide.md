# Correlation Analysis guide

The Correlation Analysis window measures the **rhythm of the ring's instantaneous velocity**. It gives:
- **the period of each channel:** how long one pulse of the velocity takes;
- **the offset between two channels:** which one pulses first, by how much, and whether that changes over time.

The main answer comes from **peaks**: find each pulse, measure the time between pulses, and pair the pulses of two
channels. Three other methods check it independently:
- **auto-correlation;**
- **cross-correlation;**
- **the periodogram.**

When the methods agree, the result is solid. When they disagree, the parameters or the data need a closer look.

## Opening the window

1. Open the results in the post-processing (Results) window.
2. Under **Data over time**, choose **Instantaneous Velocity**.
3. Click **Correlation Analysis**. The button is only active for Instantaneous Velocity.

The window analyzes the selected image and the selected `Results_N.xlsx`. If you choose another results file in the
list, the analysis window closes; open it again for the new one.

**Where the velocity comes from.** It is the same velocity as in the Data over time plot: the change in peak location
between two frames, divided by the time per frame. Each value belongs to a step between two frames and is plotted at
the time halfway between them.

## A typical workflow

1. **Check the channels and the segment.**
   - The first two channels are selected. Tick one channel for its rhythm alone, or two for their offset.
   - The segment starts as the overlap of the channels' velocity ranges: the later start + 1 to the earlier end. The
     ranges come from the post-processing "Velocity Range" settings.
2. **Look at the top plot.** The triangles should sit on the pulses you would mark by eye. If some are missing or
   extra, adjust **Min prominence** or **Min distance** (see Parameters).
3. **Compare the period estimates** in the table: from peaks, from the auto-correlation and from the periodogram.
   They should be similar.
4. **Click Run** to get the significance (p) of the cross-correlation. Changing a setting recomputes everything else
   at once, but not p, which takes a few seconds.
5. **Read the offset:** its mean ± SD, the offset-over-time plot, the cross-correlation lag and p.

## Correcting peaks by hand

When the automatic peaks are not what you see, first try **Min prominence**, **Min distance** or **Smoothing**.
Settings correct all movies the same way. If a few peaks are still wrong, correct them on the velocity plot:
- **Remove a peak:** click its triangle. It is marked with a grey ×.
- **Add a peak:** click near the curve where the peak is missing. It snaps to the nearest local maximum of the
  closest curve and is marked with a star.
- **Undo:**
  - click an added star to remove it;
  - click a grey × to bring that peak back;
  - **Restore Auto-Detection** undoes all edits.
- **Click versus drag:** a short click edits peaks; a drag (more than one frame wide) selects the segment.

The periods, pairs, offsets and every plot update at once. Edits are kept per channel by frame number, so they
survive changes of the segment and of the settings. An edit at a frame that is no longer a local maximum (after a
settings change) is ignored. The table lists the number of added and removed peaks per channel; report them in your
methods if you used them.

## The plots

### Analyzed velocity (top)
- **Bold lines:** the velocity that is actually analyzed, after preprocessing (by default the linear trend is removed,
  so it is centered on 0).
- **Faint lines (optional):** tick **Show raw velocity** (below the segment) to also draw the raw velocity over the
  whole range, shifted to sit near the bold line. It helps choose a segment; it is off by default because inside the
  segment it runs almost parallel to the analyzed curve.
- **Shaded area:** the segment. Drag across the plot to change it, or type the first and last frame on the left.
- **Triangles:** the detected peaks; **stars:** peaks added by hand; **grey ×:** peaks removed by hand. Peaks are found on the bold, analyzed curve, so a bump in the raw velocity can
  look different once the trend is removed. Changing Detrend or Smoothing changes the analyzed curve and therefore
  which peaks are found.
- **Dotted lines:** the paired peaks of the two channels.

**Why a visible bump may have no triangle:**
- it is smaller than **Min prominence** (how much a peak must stand out from its surroundings);
- it is within **Min distance** frames of a taller peak;
- it is the first or last point of the segment: a peak needs a lower point on both sides;
- it was flattened by **Smoothing**.

### Auto-correlation
How similar a channel's velocity is to itself shifted by a lag:
- **1 at lag 0;** for a rhythmic signal, it rises again at a lag of one period.
- **The dashed line** marks the first peak after lag 0: the auto-correlation period.
- **The height of that peak** shows how regular the rhythm is: how alike each cycle is to the next. The table reports
  it as **regularity**.
  - It is corrected for the shorter overlap at that lag, so a perfectly regular rhythm gives about 1.
  - The plotted curve is not corrected and sits a little lower: about 0.86 at one period for a 7-frame period in a
    49-frame segment.
- **If there is no clear second peak,** the signal is not very rhythmic in this segment.
- **The dotted line at 1/e (0.37):** the lag where the curve first drops below it is the correlation time.
  - **For a rhythm, it is set mainly by the period:** a regular oscillation falls below 0.37 at about 0.19 × the
    period (about 7.6 s for a 40 s period), however regular it is. Noise and sharp pulses shorten it a little.
  - **It is mainly useful for signals without a rhythm:** a short correlation time means the signal forgets its past
    quickly; a long one means slow, smooth changes.
  - **To judge regularity,** use the regularity value, not the correlation time.

### Cross-correlation
How similar channel 2 is to channel 1 shifted by a lag:
- **The red dot:** the main peak near lag 0. Its lag is the offset by this method; a positive lag means channel 1
  leads.
- **The grey band (after Run):** where 95% of the surrogate correlations fall (see "Significance" below). A peak
  above the band is unlikely to be chance.
- **One period of ambiguity:** for oscillations, the curve has a peak every period. The lag is ambiguous by one
  period: an offset of +9 s with a 40 s period could also be read as −31 s. The window reports the peak within half a
  period of zero.

### Offset per paired cycle
- **Dots:** the offset of each paired cycle, plotted over time.
- **Dashed line and shaded band:** the mean and ± 1 SD.
- **Reading it:**
  - a flat row of points means a steady offset;
  - a trend means the offset drifts, for example because one channel's period is slightly longer;
  - scattered points mean the timing between channels is loose.

### Periodogram
How much of the signal's variation repeats at each frequency (frequency = 1 / period). It uses the Lomb-Scargle
method, which also works with gaps in the data.
- **A clear peak** means a dominant rhythm, and its period = 1 / its frequency.
  - **The dashed line** marks the highest peak among the periods searched: the dominant period in the table.
  - **The dotted line** marks the longest period searched: half the segment. A period must repeat at least twice in
    the segment to be estimated; anything slower is drift, not rhythm.
- **Broad or several peaks:** the rhythm is irregular, or there are several rhythms.
- **Power piled up at the left:** slow drift; try the "Baseline" detrend.
- **Resolution is coarse.** Frequencies can only be told apart in steps of about 1 / segment duration. With a 200 s
  segment, periods near 40 s can only be resolved to within several seconds. The peak-based period is usually more
  precise.

## The results table

**For each channel:**

| Measure | Meaning | How to read it |
|---|---|---|
| Peaks | Number of detected peaks in the segment | Should match the pulses you see. Fewer than 3 gives a warning. |
| Period from peaks (mean ± SD) | Mean and SD of the time between adjacent peaks, with the number of cycles | **The main period estimate.** A large SD means an irregular rhythm or wrong peaks (missed or extra). |
| Period from auto-correlation | Lag of the first auto-correlation peak | Should be close to the peak period. |
| Regularity (auto-correlation at one period) | Height of the first auto-correlation peak, corrected for the overlap at that lag | **How regular the rhythm is.** About 1: every cycle is like the next. Lower: the cycles vary in length or shape, or noise is large. As a rough guide with ~50 frames: above 0.7 a clear, steady rhythm; 0.3–0.7 a rhythm with noticeable variation or noise; below ~0.3 little rhythm (noise alone typically gives 0–0.3 by chance). |
| Dominant period (periodogram) | Period of the highest periodogram peak | Should be close too; coarser resolution. |
| Correlation time (1/e) | Lag where the auto-correlation falls below 0.37 | How quickly the signal decorrelates. For a rhythm it is about 0.19 × the period, so it says little about regularity; use Regularity for that. |

**For a pair of channels:**

| Measure | Meaning | How to read it |
|---|---|---|
| Offset (mean ± SD) | Time of the channel 2 peak minus the channel 1 peak, over all paired cycles | **The main offset.** Positive: channel 1 leads. The SD shows how steady it is. |
| Paired cycles | Number of peak pairs used | Fewer than 3 gives a warning. |
| Cross-correlation peak | r and lag of the main cross-correlation peak | The lag should agree with the mean offset. r near 1 means very similar shapes and timing. |
| Significance (p) | Share of surrogates reaching the observed peak (after Run) | p < 0.05: the channels are more synchronized than chance for signals with this rhythm. |

**When the estimates disagree:**
- **The peak period differs a lot from the other two:** usually peaks were missed or doubled. Check the triangles.
- **The offset from peaks differs from the cross-correlation lag:** usually a pairing problem, or an offset close to
  half a period (ambiguous).

**Warnings (!) and notes** appear in the box at the bottom left:
- a segment that is too short;
- fewer than 3 cycles, peaks or pairs;
- missing values filled or not filled;
- few samples per cycle;
- a period difference too small to resolve;
- the offset sign convention.

## Parameters

Settings marked "recomputes" update the plots at once; the significance needs **Run**.

### Channels
- **What:** one or two channels.
  - One gives its rhythm: peaks, auto-correlation and periodogram.
  - Two also give the offset and cross-correlation.
- **Order:** the first selected channel is "channel 1" in the offset sign.
- **Three channels:** with three, analyze them in pairs. Selecting a third is refused until you untick one.

### Segment (first and last frame)
- **What:** the frames analyzed. A frame here is the frame that ends a velocity step.
- **Default:** the overlap of the selected channels' velocity ranges, [later start + 1, earlier end]. Both channels
  must have values at the same times for the correlation and the pairing.
- **Adjust:** narrow it to leave out unstable parts (the start of closure, the last frames before closure). It cannot
  go beyond the default range. **Default Segment** restores it.
- **Rule of thumb:** use at least 3, better 5 or more, cycles.

### Preprocessing
| Setting | What it does | Default | When to change it |
|---|---|---|---|
| Detrend | Removes the slow trend before analysis: **None**, **Linear** (a straight line), **Polynomial** (a curve), **Baseline** (subtract a moving average) | Linear | Use **Baseline** when the velocity drifts in waves (power piled up at the left of the periodogram). Use **None** only if the velocity has no trend. |
| Polynomial order | Order of the curve for Polynomial | 2 | 2–3 for a curved trend; higher orders can remove part of the rhythm. |
| Baseline window (frames) | Width of the moving average for Baseline | 7 | About 1–2 periods in frames. Too short removes the rhythm itself. |
| Smoothing (frames) | Moving-average smoothing after detrending; 0 = off | 0 | 2–3 frames when noise creates double peaks. Smoothing broadens peaks and can merge close ones. Keep it well below the period. |
| Z-score | Divides each series by its standard deviation (SD) | off | See below. |

**Why detrend.** The ring's velocity often changes slowly over the movie: the ring speeds up or slows down as the
wound closes. The pulses ride on top of this slow trend. The analysis is about the pulses, and the trend disturbs
every method:
- **Peaks:**
  - On a rising or falling trend, each pulse is tilted. Its top shifts a little toward the rising side, and the
    valley on one side becomes shallower.
  - Small pulses on a steep slope may not be local maxima at all, and are missed.
  - With Min prominence in **% of range**, a trend inflates the range, so the threshold becomes too high for the
    pulses.
- **Auto-correlation:** a trend makes the curve similar to itself over long lags, so the auto-correlation decays
  slowly. The dip and the peak at one period are shallow or hidden.
- **Cross-correlation:** two channels that both slow down over the movie correlate strongly even if their pulses are
  unrelated. That inflates r and broadens the peak, which can hide the true lag. This is a classic source of spurious
  correlation between time series.
- **Periodogram:** a trend puts most of the power at the lowest frequencies, and the rhythm's peak is small beside it.

Removing the trend leaves the pulses, so all four methods measure the rhythm, not the closure dynamics.

**How the trend is found.** The trend is fitted to the velocity values **inside the segment**, separately for each
channel, and then subtracted:
- **None:** nothing is fitted.
- **Linear** (default): the best-fitting straight line (least squares; MATLAB `detrend(y,1)`). Removes an overall
  speed-up or slow-down.
- **Polynomial:** the best-fitting curve of the chosen order (least squares; default 2, a parabola). Removes a curved
  trend, e.g. fast at the start, slower in the middle and faster again.
- **Baseline:** a moving average over the baseline window (default 7 frames), recomputed at every frame. At the
  segment's ends the window shrinks to the frames available. Removes slow waves as well, keeping only the faster
  changes: the pulses. The window must be longer than one pulse, about 1–2 periods. A window as short as a pulse
  follows the pulses themselves and flattens them.

The steps, in order, on the segment's values:
1. fill short gaps;
2. detrend;
3. smooth (if set);
4. subtract the mean;
5. Z-score (if set).

Two consequences:
- **The analyzed curve is always centered on 0,** whatever the Detrend setting. With None it is only shifted, not
  tilted.
- **Changing the segment changes the trend,** because it is fitted to the segment's frames only. The same frame can
  have a slightly different analyzed value with another segment.

**Choosing a method:**
- Start with **Linear**.
- If the analyzed curve still bends, for example the pulses sit higher in the middle than at the ends, try
  **Polynomial** (order 2).
- If it wanders in slow waves, or the periodogram still piles up power at the left, try **Baseline**.
- Keep the least flexible method that leaves a flat curve. A too-flexible trend (a high polynomial order, a short
  baseline window) starts to remove the rhythm itself.

**Z-score.** The name comes from statistics: a value's *z-score* is how many SDs it lies from the mean,
z = (value − mean) / SD.
- **The range after it:** each analyzed series has mean 0 and SD 1. The y axis is in SD units, not µm/s.
  - A smooth, sine-like rhythm stays within about ±1.4.
  - Sharp pulses reach about 2–3.
  - Values beyond ±3 are rare: a single large spike or a jump.
- **What it does not change:** periods, peaks found with Min prominence in **% of range**, auto- and
  cross-correlations, offsets and p. These don't depend on the size of the velocity.
- **When it helps:**
  - **Two channels with very different amplitudes** (e.g. one pulses at ±5 µm/s, the other at ±30 µm/s): the smaller
    one looks flat in the plot. Z-scored, both use the same scale, and their timing is easy to compare by eye.
  - **Min prominence in absolute units across movies of different amplitudes:** with Z-score the threshold is in SD
    units (e.g. 0.5 SD), a criterion that adapts to each movie like "% of range" does, but is less sensitive to one
    extreme point.
- **When to leave it off:** when you want to see or report the velocity in µm/s. Amplitudes are lost after Z-score.

Short gaps (missing velocity values, up to 2 frames) are filled by linear interpolation, with a warning. Longer gaps
stop the analysis of that channel: narrow the segment to avoid them.

### Peaks and pairing
| Setting | What it does | Default | When to change it |
|---|---|---|---|
| Min prominence | How much a peak must stand out from the lower points around it to count | 10 | Raise it if small noise bumps are marked; lower it if clear pulses are missed. |
| Prominence as | **% of range** (of the analyzed segment) or **velocity units** (µm/s; SD units with Z-score) | % of range | Velocity units give the same threshold for all movies; % adapts to each movie's amplitude. |
| Min distance (frames) | Peaks must be **more than** this many frames apart. Of two peaks this close or closer, only the taller is kept. | 2 (kept peaks are at least 3 frames apart; this removes only a small bump 2 frames from a taller one) | Set to about **half the expected period in frames** (e.g. 3 for a period of 6–7 frames) to remove double peaks on one pulse. Keep it below the period, or real peaks are lost. |
| Pairing window | The longest time allowed between the paired peaks of two channels (s) | blank = **auto** | See below. |

**How the peaks are found.** The window uses MATLAB's `findpeaks` (Signal Processing Toolbox) on the analyzed
curve of the segment, after detrending and smoothing. Step by step:
1. **All local maxima.** Every point higher than the point before it and at least as high as the point after it is a
   candidate.
   - **Flat tops:** when a top is flat (two or more equal values), the first point of the flat part is taken.
   - **Ends:** the first and last points of the segment are never peaks, since a peak needs a lower point on both
     sides.
2. **Min prominence.** Each candidate's prominence is measured on the whole curve (see "What prominence is" below).
   Candidates below Min prominence are dropped. With **% of range**, the threshold is that percentage of (highest −
   lowest point of the analyzed curve in the segment).
3. **Min distance.** The remaining peaks are taken from the tallest down. Each kept peak removes every smaller peak
   within Min distance frames of it, on either side. Starting from the tallest means a small bump never removes a big
   pulse.
4. **Manual corrections.** Peaks removed by hand are taken out. Peaks added by hand are put in at the nearest local
   maximum.
5. **Sub-frame timing.** Each peak's time is refined with a parabola through the peak and its two neighbors. The
   vertex of the parabola gives a time between frames, so periods and offsets are not limited to whole frames. A
   flat top of two equal points is placed halfway between them.

Example with Min distance 2: a pulse at frame 20 and a bump at frame 22 are 2 frames apart, so the bump is dropped.
A pulse at frame 27 is 7 frames away and is kept.

The periods are the times between neighboring peaks after these steps. Pairing between channels uses the same
peaks.

**What prominence is.** Prominence is how much a peak stands out from its surroundings: how far it rises above the
higher of the two valleys that separate it from higher ground on either side (the smaller of its two drops). It is the standard definition, the one
MATLAB's `findpeaks` uses. To measure it for one peak:
1. Walk left from the peak until you reach a point higher than the peak (or the start of the segment). The lowest
   point on the way is the left valley.
2. Do the same to the right.
3. The higher of the two valleys is the reference. **Prominence = peak height − reference.**

```
              P                         P = a real pulse
             / \                        prominence = P - V1 (V1 is the higher of V1, V2)
            /   \          w            w = a small wiggle on the flank of the next pulse
   ___     /     \        /\  Q         its prominence (w - v) is small, so it is ignored; Q = the next pulse
      \   /       \      /  \/ \        although it is high up
       \_/         \    /  v   \
        V1          \__/         \__
                     V2
```

Why prominence suits velocity curves:
- **A small wiggle on the flank of a big pulse** rises only a little above its nearby dip, so it is ignored even
  when it is high up.
- **A real pulse** drops into a clear valley on both sides before anything higher comes, so it is counted.
- **It doesn't depend on a baseline:** each peak is judged against its own surroundings, not against zero, so slow
  drift matters little.

Min prominence is the threshold:
- **% of range** (default 10): that percentage of the analyzed curve's full range (highest minus lowest point in the
  segment). It adapts to each movie's amplitude.
- **Velocity units:** a fixed value in µm/s, for one criterion across a set of movies.

To adjust it:
- **Raise it** (e.g. 15–25%) when noise wiggles get triangles.
- **Lower it** (e.g. 5%) when clear pulses are missed.
- **Check by eye:** each counted peak's drop to its higher neighboring valley should be clearly larger than the noise.
- **If no value separates pulses from noise,** smooth over 2–3 frames first, then correct the remaining few peaks by
  hand.

**How pairing works:**
1. Each channel 1 peak may be paired with one channel 2 peak.
2. The closest pairs in time are taken first, and each peak is used only once.
3. Only peaks closer than the pairing window are paired.

**The pairing window in auto mode is half the mean period from peaks of the two channels.** For example, periods of
38 s and 42 s give a window of 20 s. Half a period is the natural limit: an offset beyond half a period is
indistinguishable from the opposite offset to the next cycle. A peak with no partner within the window stays unpaired,
for example a missed peak in the other channel.
- **Set it smaller** when the channels are tightly coupled, to avoid pairing a peak with the wrong cycle.
- **Set it larger** only if you know the offset exceeds half a period.

### Correlation and significance
| Setting | What it does | Default | When to change it |
|---|---|---|---|
| Max lag (frames) | Largest lag shown and searched in the correlations | blank = half the segment | It must cover at least one period, or the auto-correlation period cannot be found. Larger lags rest on fewer overlapping points and are noisier. |
| Surrogates | Number of surrogates for p; 0 = no significance | 1000 | 1000 gives p to about ±0.01. Use 5000 for a final figure if p is near 0.05. |
| Surrogate method | **Phase randomization** or **Circular shift** (see below) | Phase randomization | Keep phase randomization for short rhythmic series; circular shift is for comparison or long, irregular recordings. |
| Time unit | s or min for all times in plots and table | s | Display only. |

## Saving settings and exporting

**Save Parameters** writes the settings to `correlation_parameters.xlsx` in the image's `sphincRedo` folder.
- **What is saved:** channels, segment, preprocessing, peak, pairing, correlation and significance settings, the time
  unit, and the manual peak edits.
- **The format:** one setting per row (name in column A, values from column B), like `parameters_post.xlsx`. It can
  be read and edited in Excel.
- **When it is used:** the window loads this file automatically when it opens for that image.
- **For several images,** choose **This image** or **All images** (all images in the Results window). Manual peak
  edits belong to one movie and are saved for this image only.
- **Load Parameters** reads settings from any `correlation_parameters.xlsx` or exported results file. Channels are
  matched by name.

**Export Results** saves `Correlation_Results_N_<channel 1>-<channel 2>.xlsx` in the `sphincRedo` folder (you can
choose another place). It computes the significance first if it is not done yet. The sheets:
- **results:** the results table as shown;
- **periods:** each peak-to-peak interval per channel (start time, period);
- **offsets:** each paired cycle (the times of both peaks, and the offset);
- **parameters:** all settings and manual peak edits, the software version, the date and the source `Results_N.xlsx`.
  With these, a result can be reproduced and described in the methods.

All times in the file are in seconds, whatever the display unit.

**Exporting a plot:** right-click any of the five plots.
- **Export Image...:** PNG or TIFF (with a resolution in dpi), or PDF or EPS (vector, for Illustrator). You can set
  the width and height in cm and the font size for a journal figure; blank keeps the plot as shown. The image has
  exactly the size you set.
- **Edit in New Window:** opens a copy of the plot in a normal MATLAB figure, to change anything with MATLAB's tools
  and save it yourself. This gives full control over the look, for example the legend position.
- **Save .fig and Data (CSV)...:** saves the plot as a MATLAB `.fig`, and every plotted curve as a CSV next to it
  (columns: series, x, y), for replotting in Prism or Origin.

## Significance: what the surrogates are

A **surrogate** is a fake version of channel 2 that keeps its character but has **no real timing relationship to
channel 1**.
1. The cross-correlation of channel 1 with 1000 surrogates gives the range of correlations expected by chance. That is
   the grey band.
2. **p** is the share of surrogates whose highest correlation over all lags reaches the observed peak. Taking the
   highest over all lags accounts for having searched for the peak.

**Why not a textbook p-value for r?** It assumes every time point is independent. In a rhythmic signal, neighboring
points are not independent, so two unrelated rhythms easily reach r = 0.5 and would look significant. Surrogates with
the same rhythm avoid that.

**The two methods:**
- **Phase randomization** (default):
  - **How:** splits channel 2 into its frequency components and gives each a random phase.
  - **Keeps:** the power at each frequency, i.e. the period and regularity of the rhythm.
  - **Breaks:** when its cycles happen relative to channel 1.
  - This is the standard test for correlations between autocorrelated series (Theiler et al. 1992; Ebisuzaki 1997).
  - On synthetic data like ours (about 7 cycles), it gave p = 0.005–0.018 for coupled channels and p > 0.1 for
    unrelated ones.
- **Circular shift:**
  - **How:** slides channel 2 by a random number of frames, wrapping the end to the start.
  - **Keeps:** its exact values.
  - **The problem:** with only a few regular cycles, shifts of about one period line the rhythm up again, so the test
    loses power. On the same synthetic data it gave p = 0.11–0.19 even for coupled channels.
  - It is common and fine for long recordings with many irregular events.

**Reading p:**
- **p < 0.05:** the two channels are more synchronized than two independent signals with the same rhythms would be
  by chance.
- **It does not say which channel drives the other.** The offset sign says which comes first.
- **With few cycles,** a real coupling can still give p > 0.05. Report the offset with its SD and number of cycles in
  either case.

## Limits to keep in mind

- **Time resolution:** with ~6–7 frames per period, peaks are located to within a fraction of a frame by fitting a
  parabola through the top three points. Offsets much smaller than the frame interval are still uncertain.
- **Few cycles:** periods, offsets and p from fewer than about 5 cycles are rough. The window warns below 3.
- **Close periods:** two channels whose periods differ by ΔP need about P / ΔP cycles to tell the periods apart. The
  window notes when the segment is too short for that.
- **Results files:** the analysis uses the velocity ranges and peak locations of the selected `Results_N.xlsx`.
  Change the velocity range in post-processing and write the results again to change the default segment.

## Suggested methods text

> Oscillations of the instantaneous ring velocity were analyzed in Sphinctalyzer (v0.3.0). Velocity series of each
> channel were linearly detrended over the common analysis window. Peaks were detected with a minimum prominence of
> 10% of the signal range and located with sub-frame precision by parabolic interpolation. The period was the mean
> interval between successive peaks. The offset between channels was the mean time difference of peaks paired one to
> one within half a period. Periods and offsets were confirmed by the normalized auto- and cross-correlation and by
> the Lomb-Scargle periodogram. The significance of the cross-correlation peak was assessed with 1000
> phase-randomized surrogates of the second channel (Theiler et al., 1992; Ebisuzaki, 1997).

Adjust the parameters in the text to the ones you used.

## References

- Theiler J, Eubank S, Longtin A, Galdrikian B, Farmer JD (1992). Testing for nonlinearity in time series: the method
  of surrogate data. *Physica D* 58:77–94.
- Ebisuzaki W (1997). A method to estimate the statistical significance of a correlation when the data are serially
  correlated. *Journal of Climate* 10:2147–2153.
- Schreiber T, Schmitz A (2000). Surrogate time series. *Physica D* 142:346–382.
- Pyper BJ, Peterman RM (1998). Comparison of methods to account for autocorrelation in correlation analyses of fish
  data. *Canadian Journal of Fisheries and Aquatic Sciences* 55:2127–2140.
- Lomb NR (1976). Least-squares frequency analysis of unequally spaced data. *Astrophysics and Space Science*
  39:447–462; Scargle JD (1982). *Astrophysical Journal* 263:835–853.
