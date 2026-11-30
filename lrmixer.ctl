/**
 *  Lightroom-style Color Mixer (HSL) + Saturation, ART CTL script.
 *
 *  Model: Camera Raw's mixer behaves like an HSV lookup in LINEAR ProPhoto RGB
 *  (finding reported by the RAWmakase project, docs/color-mixer.md, measured on
 *  Camera Raw 18.6/18.7).
 *
 *  This is an *approximation* of the behaviour, based on analytic
 *  formulas that were matched against the tables of RAWmakase (which
 *  were supposedly matched to the Lightroom / Camera Raw renders, but
 *  I don't know).
 *
 *  Controls: Hue, Saturation and Luminance sliders per band (8 bands, as in
 *  Lightroom's Color Mixer), plus a global Saturation slider.
 *
 */

// @ART-label: "Lightroom-style color mixer"
// @ART-description: "Approximation of Lightroom's Color Mixer: hue, saturation and luminance sliders for each of 8 color bands, plus global saturation, operating in linear ProPhoto RGB. Based on findings by the RAWmakase project; it is an approximation, not an exact match."
// @ART-author: "Alberto Griggio"
// @ART-license: "GPL-3.0-or-later"
// @ART-colorspace: "ProPhoto"

import "_artlib";

// ProPhoto luminance weights (Y row of the ROMM RGB matrix).
const float PRO_LUMA[3] = {0.2880402, 0.7118741, 0.0000857};


// ---------------------------------------------------------------------------
// HSV (hexcone) on linear ProPhoto. Hue in turns [0, 1).
// ---------------------------------------------------------------------------
float[3] rgb2hsv(float r, float g, float b)
{
    float mx = fmax(r, fmax(g, b));
    float mn = fmin(r, fmin(g, b));
    float d = mx - mn;
    float h = 0;
    float s = 0;
    if (mx > 0) {
        s = d / mx;
    }
    if (d > 0) {
        if (mx == r) {
            h = (g - b) / d;
            if (h < 0) {
                h = h + 6;
            }
        } else if (mx == g) {
            h = (b - r) / d + 2;
        } else {
            h = (r - g) / d + 4;
        }
        h = h / 6;
    }
    float res[3] = {h, s, mx};
    return res;
}


float[3] hsv2rgb(float h, float s, float v)
{
    float hh = h - floor(h);
    float x = hh * 6;
    float i = floor(x);
    float f = x - i;
    float p = v * (1 - s);
    float q = v * (1 - s * f);
    float t = v * (1 - s * (1 - f));
    float res[3];
    if (i < 0.5) {
        res[0] = v; res[1] = t; res[2] = p;
    } else if (i < 1.5) {
        res[0] = q; res[1] = v; res[2] = p;
    } else if (i < 2.5) {
        res[0] = p; res[1] = v; res[2] = t;
    } else if (i < 3.5) {
        res[0] = p; res[1] = q; res[2] = v;
    } else if (i < 4.5) {
        res[0] = t; res[1] = p; res[2] = v;
    } else {
        res[0] = v; res[1] = p; res[2] = q;
    }
    return res;
}


// ---------------------------------------------------------------------------
// Band model. Order: red, orange, yellow, green, aqua, blue, purple, magenta.
// Centres and widths were set by hand after reading RAWmakase's measured
// Camera Raw tables (HSV hue of linear ProPhoto, in turns; Gaussian sigma
// derived from the measured full width at half maximum). Hue spans are the
// measured shift at slider +-100 (mid saturation), asymmetric per band.
// ---------------------------------------------------------------------------
const float BAND_CENTER[8] = {
    -0.003, 0.078, 0.162, 0.268, 0.456, 0.626, 0.766, 0.902
};
const float BAND_SIGMA[8] = {
    0.036, 0.032, 0.035, 0.058, 0.078, 0.065, 0.056, 0.048
};
const float HUE_SPAN_POS[8] = {
    0.077, 0.078, 0.106, 0.165, 0.170, 0.112, 0.132, 0.080
};
const float HUE_SPAN_NEG[8] = {
    0.077, 0.077, 0.088, 0.102, 0.158, 0.172, 0.109, 0.132
};

// Saturation slider: +100 is about a doubling (log2 ~ 1.05) for mid
// saturations, fading out for very saturated colours; -100 goes to gray.
const float SAT_POS_LOG2 = 1.05;
const float SAT_POS_FADE_LO = 0.34; // saturation where the +gain starts to fade
const float SAT_POS_FADE_HI = 0.90; // ... and where it has vanished
// Negative saturation also darkens (HSV value) by about 0.9 * s EV at -100.
const float SAT_NEG_DARK = 0.90;

// Luminance slider (log2 of HSV value), measured at s ~ 0.34, v ~ 0.30:
// -100 -> about -0.8, +100 -> about +0.55. The effect grows roughly linearly
// with saturation (reaching ~ -2.3 / +1.0 at s ~ 0.84) and peaks for mid values.
const float LUM_DARK_EV  = 0.80;
const float LUM_LIGHT_EV = 0.55;
const float LUM_DARK_SAT_GAIN  = 2.9; // extra factor from s=0.34 to s=0.84
const float LUM_LIGHT_SAT_GAIN = 1.8;
const float LUM_DARK_EXP  = 1.6;      // slider curve exponents (RAWmakase fit)
const float LUM_LIGHT_EXP = 0.79;

// Luminance slider also moves saturation (log2): -0.40 for +100, +0.25 for -100
// at mid saturation and value.
const float LUM_CROSS_POS = -0.40;
const float LUM_CROSS_NEG = 0.25;

// Colours below this HSV saturation fade out of the mixer (neutrals untouched).
const float NEUTRAL_FADE = 0.058;


float hue_dist(float a, float b)
{
    float d = a - b;
    d = d - floor(d + 0.5);
    return fabs(d);
}


float smooth01(float x)
{
    float t = clamp(x, 0, 1);
    return t * t * (3 - 2 * t);
}


// Luminance slider: signed slider value f in [-1, 1], colour saturation s.
float lum_ev(float f, float s)
{
    float a = clamp(fabs(f), 0, 1);
    float sf = 0.35 + 0.65 * clamp(s / 0.34, 0, 1);
    if (f < 0) {
        float extra = 1 + (LUM_DARK_SAT_GAIN - 1) * smooth01((s - 0.34) / 0.5);
        return -LUM_DARK_EV * pow(a, LUM_DARK_EXP) * sf * extra;
    }
    float extra2 = 1 + (LUM_LIGHT_SAT_GAIN - 1) * smooth01((s - 0.34) / 0.5);
    return LUM_LIGHT_EV * pow(a, LUM_LIGHT_EXP) * sf * extra2;
}


// Saturation slider: log2 gain of HSV saturation.
float sat_log2(float f, float s)
{
    float x = clamp(f, -1, 1);
    if (x >= 0) {
        float lowf = 0.6 + 0.4 * clamp(s / 0.17, 0, 1);
        float fade = 1 - smooth01((s - SAT_POS_FADE_LO) /
                                  (SAT_POS_FADE_HI - SAT_POS_FADE_LO));
        return SAT_POS_LOG2 * x * lowf * fade;
    }
    return 0;
}


// ---------------------------------------------------------------------------
// Global Saturation (Camera Raw RAW SDR operator as reported by RAWmakase):
//   out_c = max(0, Y + clamp((1+s)(p_c - Y), -scale(1-w_c), +scale(1-w_c)))
// ---------------------------------------------------------------------------
float[3] apply_saturation(float pr, float pg, float pb, float sat)
{
    float p[3] = {fmax(pr, 0), fmax(pg, 0), fmax(pb, 0)};
    float y = p[0] * PRO_LUMA[0] + p[1] * PRO_LUMA[1] + p[2] * PRO_LUMA[2];
    float scale = fmax(1, fmax(p[0], fmax(p[1], p[2])));
    float k = 1 + clamp(sat, -1, 1);
    float res[3];
    for (int c = 0; c < 3; c = c + 1) {
        float lim = scale * (1 - PRO_LUMA[c]);
        res[c] = fmax(0, y + clamp(k * (p[c] - y), -lim, lim));
    }
    return res;
}


// ---------------------------------------------------------------------------
// Parameters: 3 groups x 8 bands, plus global Saturation.
// ---------------------------------------------------------------------------
// @ART-param: ["gsat", "Saturation", -100, 100, 0]
// @ART-param: ["hr", "Red", -100, 100, 0, "Hue"]
// @ART-param: ["ho", "Orange", -100, 100, 0, "Hue"]
// @ART-param: ["hy", "Yellow", -100, 100, 0, "Hue"]
// @ART-param: ["hg", "Green", -100, 100, 0, "Hue"]
// @ART-param: ["ha", "Aqua", -100, 100, 0, "Hue"]
// @ART-param: ["hb", "Blue", -100, 100, 0, "Hue"]
// @ART-param: ["hp", "Purple", -100, 100, 0, "Hue"]
// @ART-param: ["hm", "Magenta", -100, 100, 0, "Hue"]
// @ART-param: ["sr", "Red", -100, 100, 0, "Saturation"]
// @ART-param: ["so", "Orange", -100, 100, 0, "Saturation"]
// @ART-param: ["sy", "Yellow", -100, 100, 0, "Saturation"]
// @ART-param: ["sg", "Green", -100, 100, 0, "Saturation"]
// @ART-param: ["sa", "Aqua", -100, 100, 0, "Saturation"]
// @ART-param: ["sb", "Blue", -100, 100, 0, "Saturation"]
// @ART-param: ["sp", "Purple", -100, 100, 0, "Saturation"]
// @ART-param: ["sm", "Magenta", -100, 100, 0, "Saturation"]
// @ART-param: ["lr", "Red", -100, 100, 0, "Luminance"]
// @ART-param: ["lo", "Orange", -100, 100, 0, "Luminance"]
// @ART-param: ["ly", "Yellow", -100, 100, 0, "Luminance"]
// @ART-param: ["lg", "Green", -100, 100, 0, "Luminance"]
// @ART-param: ["la", "Aqua", -100, 100, 0, "Luminance"]
// @ART-param: ["lb", "Blue", -100, 100, 0, "Luminance"]
// @ART-param: ["lp", "Purple", -100, 100, 0, "Luminance"]
// @ART-param: ["lm", "Magenta", -100, 100, 0, "Luminance"]

void ART_main(varying float r, varying float g, varying float b,
              output varying float rout,
              output varying float gout,
              output varying float bout,
              int gsat,
              int hr, int ho, int hy, int hg, int ha, int hb, int hp, int hm,
              int sr, int so, int sy, int sg, int sa, int sb, int sp, int sm,
              int lr, int lo, int ly, int lg, int la, int lb, int lp, int lm)
{
    const float hue_v[8] = {hr, ho, hy, hg, ha, hb, hp, hm};
    const float sat_v[8] = {sr, so, sy, sg, sa, sb, sp, sm};
    const float lum_v[8] = {lr, lo, ly, lg, la, lb, lp, lm};

    bool mixer_on = false;
    for (int i = 0; i < 8; i = i + 1) {
        if (hue_v[i] != 0 || sat_v[i] != 0 || lum_v[i] != 0) {
            mixer_on = true;
        }
    }

    // ART gives us linear ProPhoto directly
    float pp[3] = {r, g, b};

    // global Saturation
    if (gsat != 0) {
        float sp3[3] = apply_saturation(pp[0], pp[1], pp[2], gsat / 100.0);
        pp[0] = sp3[0];
        pp[1] = sp3[1];
        pp[2] = sp3[2];
    }

    // color mixer
    if (mixer_on) {
        float c0 = fmax(pp[0], 0);
        float c1 = fmax(pp[1], 0);
        float c2 = fmax(pp[2], 0);
        float hsv[3] = rgb2hsv(c0, c1, c2);
        float h = hsv[0];
        float s = hsv[1];
        float v = hsv[2];

        // neutrals fade out
        float t = clamp(s / NEUTRAL_FADE, 0, 1);
        float fade = t * t * (3 - 2 * t);

        if (fade > 0 && v > 0) {
            float w[8];
            float wsum = 0;
            for (int i = 0; i < 8; i = i + 1) {
                w[i] = gauss(0, BAND_SIGMA[i] * BAND_SIGMA[i],
                             hue_dist(h, BAND_CENTER[i]));
                wsum = wsum + w[i];
            }
            wsum = fmax(wsum, 1e-9);

            float dh = 0;
            float gain = 0;
            float ev = 0;
            float cross = 0;
            float hlow = 0.4 + 0.6 * smooth01(s / 0.25);
            float vmid = smooth01((v - 0.1) / 0.3);
            float sm = smooth01(s / 0.34);
            for (int i = 0; i < 8; i = i + 1) {
                float wn = w[i] / wsum;
                float hv = hue_v[i] / 100.0;
                float span = HUE_SPAN_POS[i];
                if (hv < 0) {
                    span = HUE_SPAN_NEG[i];
                }
                dh = dh + wn * hv * span * hlow;

                float sv = sat_v[i] / 100.0;
                float sl2 = sat_log2(sv, s);
                float sg = exp2(sl2);
                if (sv < 0) {
                    sg = 1 + sv;                       // linear to gray at -100
                    ev = ev + wn * sv * SAT_NEG_DARK * s;
                }
                gain = gain + wn * sg;

                float lv = lum_v[i] / 100.0;
                ev = ev + wn * lum_ev(lv, s);
                float cx = LUM_CROSS_POS;
                if (lv < 0) {
                    cx = LUM_CROSS_NEG;
                }
                cross = cross + wn * cx * fabs(lv) * sm * vmid;
            }
            // fade blends each effect toward "no change"
            dh = dh * fade;
            gain = 1 + (gain - 1) * fade;
            ev = ev * fade;
            cross = cross * fade;

            float s2 = clamp(s * gain * exp2(cross), 0, 1);
            float v2 = v * exp2(ev);
            float mixed[3] = hsv2rgb(h + dh, s2, v2);
            pp[0] = mixed[0];
            pp[1] = mixed[1];
            pp[2] = mixed[2];
        } else {
            pp[0] = c0;
            pp[1] = c1;
            pp[2] = c2;
        }
    }

    // exact pass-through when nothing is set
    if (gsat == 0 && !mixer_on) {
        rout = r;
        gout = g;
        bout = b;
    } else {
        rout = pp[0];
        gout = pp[1];
        bout = pp[2];
    }
}
