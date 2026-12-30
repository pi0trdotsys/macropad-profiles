## MacroPad 1.5.3: livelier and smoother HUD

- New backdrops for the open panel and the pill: a wash of the profile (or album cover) colour, halos behind the profile dot, cover and knob, and rings spreading from the knob.
- Much faster drawing: the backdrop is painted once and then copied, and frames go straight into the window's pixels. A frame takes about 4-10 ms instead of 17-35 ms (measured at 150% scaling).