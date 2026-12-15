# Derive a readable bar palette from one wallpaper's top strip.
#
# Fed by wallcolors.sh:
#   AVG <hex>              -- mean colour of the strip the bar sits on
#   HIST <count> <hex>     -- one line per colour of the quantized strip
#   SEG <hex>              -- the strip sliced left-to-right, one line per slice
#
# Prints `key=value` lines for one wallpaper. The idea:
#
#   * hue comes from the wallpaper (the most colourful *common* colour in the
#     strip), so the bar visibly belongs to the picture behind it;
#   * lightness does not -- it is chosen purely for contrast, and the text is
#     pushed to whichever end of the scale the pill leaves free;
#   * every contrast check is made against the pill *as composited over the
#     wallpaper*, per slice, because that is the only contrast the eye sees
#     through a translucent pill.
#
# That last point is why this cannot be a simple "recolour to the dominant hue":
# a translucent pill over a busy wallpaper keeps almost none of its nominal
# contrast, so the check has to happen after the alpha blend, not before -- and
# separately at each point along the bar, because one wallpaper can be pitch
# dark under the workspaces and blown out under the clock.

function max(a, b) { return a > b ? a : b }
function min(a, b) { return a < b ? a : b }
function clamp(v, lo, hi) { return v < lo ? lo : (v > hi ? hi : v) }

function hexval(h, i) { return strtonum("0x" substr(h, i, 2)) }

# ---- sRGB <-> HSL -----------------------------------------------------------
function rgb2hsl(r, g, b,   mx, mn, d) {
    r /= 255; g /= 255; b /= 255
    mx = max(r, max(g, b)); mn = min(r, min(g, b)); d = mx - mn
    HSL_L = (mx + mn) / 2
    if (d == 0) { HSL_H = 0; HSL_S = 0; return }
    HSL_S = d / (1 - ((2 * HSL_L - 1) < 0 ? -(2 * HSL_L - 1) : (2 * HSL_L - 1)))
    if      (mx == r) HSL_H = 60 * (((g - b) / d) % 6)
    else if (mx == g) HSL_H = 60 * ((b - r) / d + 2)
    else              HSL_H = 60 * ((r - g) / d + 4)
    if (HSL_H < 0) HSL_H += 360
}

function hue2ch(p, q, t) {
    if (t < 0) t += 1; if (t > 1) t -= 1
    if (t < 1.0/6) return p + (q - p) * 6 * t
    if (t < 1.0/2) return q
    if (t < 2.0/3) return p + (q - p) * (2.0/3 - t) * 6
    return p
}

# Result goes into RGB_R/G/B as 0..255 integers.
function hsl2rgb(h, s, l,   q, p) {
    h = (h % 360) / 360
    if (s == 0) { RGB_R = RGB_G = RGB_B = int(l * 255 + 0.5); return }
    q = l < 0.5 ? l * (1 + s) : l + s - l * s
    p = 2 * l - q
    RGB_R = int(clamp(hue2ch(p, q, h + 1.0/3), 0, 1) * 255 + 0.5)
    RGB_G = int(clamp(hue2ch(p, q, h),         0, 1) * 255 + 0.5)
    RGB_B = int(clamp(hue2ch(p, q, h - 1.0/3), 0, 1) * 255 + 0.5)
}

function hsl2hex(h, s, l) {
    hsl2rgb(h, s, l)
    return sprintf("#%02x%02x%02x", RGB_R, RGB_G, RGB_B)
}

# ---- WCAG contrast ----------------------------------------------------------
function lin(c) {
    c /= 255
    return c <= 0.03928 ? c / 12.92 : ((c + 0.055) / 1.055) ^ 2.4
}
function rellum(r, g, b) { return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b) }

function contrast(l1, l2) {
    return (max(l1, l2) + 0.05) / (min(l1, l2) + 0.05)
}

# Near-worst-case contrast of a foreground luminance across the strip. The pill
# is translucent and the wallpaper under it is not uniform -- a picture that is
# dark at one end and blown out at the other has no single "background"
# luminance -- so legibility is judged segment by segment.
#
# This returns a low percentile rather than the true minimum on purpose. Taking
# the minimum lets one blown-out sliver (a lens flare, a sunlit corner) dictate
# the entire bar, which in practice flips a wallpaper that is dark almost
# everywhere into a fully light bar. Ignoring the worst SLACK segments keeps
# that from happening while still reacting to a genuinely half-bright strip.
function pct_contrast(fl,   j, cs, k) {
    for (j = 1; j <= NSEG; j++) cs[j] = contrast(fl, PILL_LUM[j])
    k = int(NSEG * 0.15) + 1
    asort(cs)
    return cs[k]
}

# Same, for an hsl foreground.
function contrast_on_pill(h, s, l) {
    hsl2rgb(h, s, l)
    return pct_contrast(rellum(RGB_R, RGB_G, RGB_B))
}

# ---- input ------------------------------------------------------------------
$1 == "AVG"  { avg = $2 }
$1 == "HIST" { hcount[++n] = $2; hhex[n] = $3 }
$1 == "SEG"  { NSEG++
               segr[NSEG] = hexval($2, 1)
               segg[NSEG] = hexval($2, 3)
               segb[NSEG] = hexval($2, 5) }

END {
    # ---- the strip the bar sits on -----------------------------------------
    ar = hexval(avg, 1); ag = hexval(avg, 3); ab = hexval(avg, 5)
    striplum = rellum(ar, ag, ab)
    rgb2hsl(ar, ag, ab)
    striph = HSL_H

    # Degrade to the single average if the caller sent no segments.
    if (NSEG == 0) { NSEG = 1; segr[1] = ar; segg[1] = ag; segb[1] = ab }

    # ---- pick the accent hue ------------------------------------------------
    # Score each quantized color by how colorful it is and how much of the
    # strip it covers. sqrt(count) keeps a large flat background from always
    # winning over a smaller but far more saturated highlight, and the +0.12
    # floor keeps a fully grey wallpaper from scoring every bucket at zero.
    besth = striph; bests = 0; bestscore = -1
    for (i = 1; i <= n; i++) {
        rgb2hsl(hexval(hhex[i], 1), hexval(hhex[i], 3), hexval(hhex[i], 5))
        # Near-black and near-white pixels have unstable, meaningless hues.
        if (HSL_L < 0.06 || HSL_L > 0.94) continue
        score = sqrt(hcount[i]) * (HSL_S + 0.12)
        if (score > bestscore) { bestscore = score; besth = HSL_H; bests = HSL_S }
    }

    # ---- the pill ------------------------------------------------------------
    # The pill keeps the existing look: a translucent tint, not an opaque block.
    #
    # Its lightness sits near the middle, nudged only slightly by the wallpaper.
    # That is not the obvious choice -- the instinct is to swing it hard away
    # from the wallpaper (near-white pills over a dark picture) -- but a pill
    # that far out lands the *composite* near the middle, which is the one place
    # neither light nor dark text can clear AA without going opaque. Keeping the
    # pill mid-tone pushes the composite to whichever side the wallpaper is
    # already on, and the text then has the whole other end to itself. Measured
    # over the wallpapers here plus flat/neon/blown-out synthetics, this is what
    # lets every case clear 4.5:1 at the fixed pill alpha below.
    palewall = (striplum > 0.35)
    bg_l = palewall ? 0.50 : 0.46

    bg_s = clamp(bests * 0.80, 0.18, 0.60)

    hsl2rgb(besth, bg_s, bg_l)
    bg_r = RGB_R; bg_g = RGB_G; bg_b = RGB_B

    # Every pill uses the same opacity regardless of wallpaper; only the text
    # lightness is walked to find contrast at that fixed alpha.
    alpha = 0.60

    # The pill as the eye actually sees it: the translucent fill blended
    # over each slice of the wallpaper strip underneath.
    for (j = 1; j <= NSEG; j++) {
        pr = alpha * bg_r + (1 - alpha) * segr[j]
        pg = alpha * bg_g + (1 - alpha) * segg[j]
        pb = alpha * bg_b + (1 - alpha) * segb[j]
        PILL_LUM[j] = rellum(pr, pg, pb)
    }

    # Light or dark type is decided by which one holds up better at its
    # *worst* point along the bar -- not by whether the pill "looks dark".
    lighttext = (pct_contrast(1.0) > pct_contrast(0.0))

    if (lighttext) { fg_l = 0.90; dim_l = 0.66; on_l = 0.08; step =  0.02 }
    else           { fg_l = 0.18; dim_l = 0.40; on_l = 0.97; step = -0.02 }

    fg_s  = clamp(bests * 1.10, 0.30, 0.80)
    dim_s = clamp(bests * 0.45, 0.05, 0.32)

    # Walk the text lightness toward its extreme until it clears AA (4.5:1),
    # desaturating as it goes because a very light or very dark hue cannot
    # hold saturation. This is the step that makes the result readable
    # rather than merely wallpaper-coloured.
    for (i = 0; i < 60; i++) {
        if (contrast_on_pill(besth, fg_s, fg_l) >= 4.5) break
        fg_l = clamp(fg_l + step, 0.02, 0.99)
        fg_s = clamp(fg_s * 0.97, 0.10, 0.80)
    }

    # Same walk for the muted colour, at the AA-large threshold (3:1) -- muted
    # text is meant to recede, just not to vanish.
    for (i = 0; i < 60; i++) {
        if (contrast_on_pill(besth, dim_s, dim_l) >= 3.0) break
        dim_l = clamp(dim_l + step, 0.02, 0.99)
    }

    # ---- alert colour -------------------------------------------------------
    # Disconnected network and the kill button stay red on principle. Its
    # lightness gets the same walk as the text, but starting from a band that
    # keeps it recognisably red -- chasing fg_l instead would wash a red that
    # had to travel far for contrast out into pink.
    # The lightness band is deliberately narrow and the target only 3:1: a red
    # walked far enough to clear 4.5 on a mid-tone pill stops being red (it goes
    # to near-white or near-black), and an alert that no longer reads as an
    # alert is worse than one a little short of AA.
    alert_s = 0.78
    alert_l = lighttext ? 0.62 : 0.38
    for (i = 0; i < 20; i++) {
        if (contrast_on_pill(358, alert_s, alert_l) >= 3.0) break
        alert_l = clamp(alert_l + step, 0.30, 0.74)
    }

    printf "fg=%s\n",       hsl2hex(besth, fg_s, fg_l)
    printf "dim=%s\n",      hsl2hex(besth, dim_s, dim_l)
    printf "on=%s\n",       hsl2hex(besth, 0.15, on_l)
    printf "alert=%s\n",    hsl2hex(358, alert_s, alert_l)
    printf "bg=%d,%d,%d\n", bg_r, bg_g, bg_b
    printf "alpha=%.2f\n",  alpha
    printf "solid=%s\n",    hsl2hex(besth, bg_s, bg_l)
    printf "hue=%d\n",      besth
    printf "lighttext=%d\n", lighttext
    printf "ratio=%.2f\n",  contrast_on_pill(besth, fg_s, fg_l)
}
