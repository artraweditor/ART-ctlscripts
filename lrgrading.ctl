/**
 *  Lightroom-style Color Grading (Shadows / Midtones / Highlights / Global,
 *  Blending, Balance, per-region Luminance), ART CTL script.
 *
 *  Model: Camera Raw's color grading is a curve per channel of LINEAR ProPhoto
 *  RGB: a channel's output depends on that channel's input only (finding
 *  reported by the RAWmakase project, docs/color-mixer.md, measured on
 *  Camera Raw 18.7). A region's tint is a gain 1 + K*s*w(E)*e (Shadows) or a
 *  log gain (Midtones, Highlights, Global), where w is the region's profile
 *  along the encoded channel value E and e a per-channel tint vector built from
 *  the wheel's hue. Regions multiply. Luminance is one curve per region,
 *  applied before the tint. Blending widens the region profiles, Balance moves
 *  them along the tones; Global ignores both and is pinned at white.
 *
 *  This is an *approximation* of the behaviour, based on analytic
 *  formulas that were matched against the tables of RAWmakase (which
 *  were supposedly matched to the Lightroom / Camera Raw renders, but
 *  I don't know).
 *
 *  Controls: each wheel is a float[2] hue/saturation control (ART's own widget:
 *  hue = JzAzBz angle, saturation 0..1). The tint direction is built from that
 *  same JzAzBz hue, so the colour you see on the control is the tint colour.
 */

// @ART-label: "Lightroom-style color grading"
// @ART-description: "Approximation of Lightroom's Color Grading: color wheels for shadows, midtones, highlights and global, with blending, balance and per-region luminance, operating in linear ProPhoto RGB. Based on findings by the RAWmakase project; it is an approximation, not an exact match."
// @ART-author: "Alberto Griggio"
// @ART-license: "GPL-3.0-or-later"
// @ART-colorspace: "ProPhoto"

import "_artlib";

// ---------------------------------------------------------------------------
// Constants
// ---------------------------------------------------------------------------

// ProPhoto luminance weights (Y row of the ROMM RGB matrix).
const float PRO_LUMA[3] = {0.2880402, 0.7118741, 0.0000857};

// XYZ (D65) -> linear ProPhoto (D50): inv(M_ProPhoto_D50) * inv(d65_d50).
// Applied to column vectors, written out explicitly in xyz65_to_pro().
const float X65_TO_PP[3][3] = {
    { 1.403215278, -0.223139971, -0.101553098},
    {-0.526271514,  1.481660962,  0.017031385},
    {-0.011190456,  0.018230085,  0.911442697}
};

// Reference colour used to turn a JzAzBz hue into a tint direction: a neutral of
// luminance 100 (JzAzBz treats RGB 1 as 1 cd/m^2, as ART does) with chroma
// JZ_REF_C. Only the direction matters (it is normalised below).
const float JZ_REF_J = 0.16717355;   // Jz of a neutral D65 white, Y = 100
const float JZ_REF_C = 0.1;

// Encoded channel value E = v^(1/ENC_GAMMA), like Camera Raw's curve axis.
const float ENC_GAMMA = 2.2;

// Region profiles over E (0..1). 
const float BOUND_SM = 0.30;     // shadows fall off around here at Blending 0
const float BLEND_SHIFT = 0.20;  // ... and move up by this at Blending 100
const float BLEND_MIN = 0.15;    // smoothstep half-width at Blending 0
const float BLEND_SPAN = 0.25;   // extra half-width at Blending 100
const float BAL_SHIFT = 0.20;    // boundary shift at Balance +-100 (+ => lower)
const float MID_CENTER = 0.47;   // midtone bump centre / sigma
const float MID_SIGMA = 0.24;
const float MID_BAL_SHIFT = 0.22;
const float HIGH_CENTER = 0.49;  // highlights rise around here
                                 // (-0.1 at Blending 100)
const float HIGH_WIDTH = 1.25;   // highlight half-width relative to the shadows'
const float HIGH_PIN = 10.0;     // highlights fade to 0 at white: 1 - E^HIGH_PIN
const float GLOBAL_PIN = 1.4;    // Global fades to 0 at white: 1 - E^GLOBAL_PIN

// Tint strength at saturation 1, and how far the other channels go the other
// way: e_c = (1 + MU) h_c - MU with h the wheel colour (0..1 per channel, one
// channel 0, one 1). Shadows: linear gain 1 + K s w e; the others log2 gain.
const float K_SHADOW = 1.50;  const float MU_SHADOW = 0.44;
const float K_MID    = 0.58;  const float MU_MID    = 1.15;
const float K_HIGH   = 0.32;  const float MU_HIGH   = 1.55;
const float K_GLOBAL = 0.83;  const float MU_GLOBAL = 0.98;
// Camera Raw stops darkening a channel at about this fraction of its value.
const float SHADOW_FLOOR = 0.12;

// Luminance. Darkening multiplies a channel by 1 - |a| D w (D per region);
// lifting adds LUM_LIFT*a*w in encoded values; Global is a gain pinned at white.
const float LUM_D_SHADOW = 1.00;
const float LUM_D_MID    = 0.32;
const float LUM_D_HIGH   = 0.26;
const float LUM_LIFT     = 0.10;
const float LUM_GLOBAL_EV = 0.72;


// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------
float smooth01(float a, float b, float x)
{
    float t = clamp((x - a) / fmax(b - a, 1e-6), 0, 1);
    return t * t * (3 - 2 * t);
}


// Region weights at encoded value e: [shadows, midtones, highlights]. They
// are not a partition of unity: like Camera Raw's they overlap and carry an
// amplitude that Blending and Balance change.
float[3] region_weights(float e, float bl, float ba)
{
    float wd = BLEND_MIN + BLEND_SPAN * bl;

    float b1 = clamp(BOUND_SM + BLEND_SHIFT * bl - BAL_SHIFT * ba, 0.05, 0.90);
    float ws = 1 - smooth01(b1 - wd, b1 + wd, e);

    float cm = MID_CENTER - MID_BAL_SHIFT * ba;
    float sg = MID_SIGMA * (1 + 0.5 * bl);
    float amp_m = 1 + 0.65 * ba;
    if (ba >= 0) {
        amp_m = pow(1.35, ba);
    }
    float x = (e - cm) / sg;
    float wm = amp_m * exp(-x * x);

    float b2 = HIGH_CENTER - 0.1 * bl - BAL_SHIFT * ba;
    float wdh = wd * HIGH_WIDTH;
    float amp_h = exp2(1.43 * ba) * exp2(1.5 * fmax(bl - 0.5, 0));
    float wh = amp_h * smooth01(b2 - wdh, b2 + wdh, e) *
        (1 - pow(clamp(e, 0, 1), HIGH_PIN));

    float res[3] = {ws, wm, wh};
    return res;
}


float[3] xyz65_to_pro(float x, float y, float z)
{
    float res[3];
    res[0] = X65_TO_PP[0][0] * x + X65_TO_PP[0][1] * y + X65_TO_PP[0][2] * z;
    res[1] = X65_TO_PP[1][0] * x + X65_TO_PP[1][1] * y + X65_TO_PP[1][2] * z;
    res[2] = X65_TO_PP[2][0] * x + X65_TO_PP[2][1] * y + X65_TO_PP[2][2] * z;
    return res;
}


// Wheel colour h for a JzAzBz hue angle hz (radians): the hue's colour in
// linear ProPhoto, scaled so its smallest channel is 0 and its largest 1 (the
// shape of a colour wheel's fully saturated colour). Zero when inactive.
float[3] wheel_color(float hz, bool active)
{
    float res[3] = {0, 0, 0};
    if (active) {
        float jab[3] = {JZ_REF_J, JZ_REF_C * cos(hz), JZ_REF_C * sin(hz)};
        float xyz[3] = jzazbz2d65xyz(jab);
        float t[3] = xyz65_to_pro(xyz[0], xyz[1], xyz[2]);
        float mn = fmin(t[0], fmin(t[1], t[2]));
        float mx = fmax(t[0], fmax(t[1], t[2]));
        float sp = fmax(mx - mn, 1e-9);
        res[0] = (t[0] - mn) / sp;
        res[1] = (t[1] - mn) / sp;
        res[2] = (t[2] - mn) / sp;
    }
    return res;
}


// One region's luminance on a channel value v. w = region weight at v's
// encoded position, d = the region's darkening strength, a in -1..1.
float region_luminance(float v, float w, float d, float a)
{
    float wc = fmin(w, 1.0); // Balance/Blending amplitudes above 1
                             // only shape the tint
    if (a < 0) {
        return v * fmax(1 + a * d * wc, 0);
    }
    float e = pow(fmax(v, 0), 1.0 / ENC_GAMMA) + a * LUM_LIFT * wc;
    return pow(fmax(e, 0), ENC_GAMMA);
}


// Global luminance: a gain that fades to 1 at white.
float global_luminance(float v, float a)
{
    return v * exp2(a * LUM_GLOBAL_EV * (1 - fmin(v, 1)));
}


// ---------------------------------------------------------------------------
// Parameters. Wheels are ART's hue/saturation widget (float[2]).
// ---------------------------------------------------------------------------
// @ART-param: ["wsh", "Shadows", [0.0, 0.0], "Tint", "Hue and saturation of the shadow tint"]
// @ART-param: ["wmi", "Midtones", [0.0, 0.0], "Tint", "Hue and saturation of the midtone tint"]
// @ART-param: ["whi", "Highlights", [0.0, 0.0], "Tint", "Hue and saturation of the highlight tint"]
// @ART-param: ["wgl", "Global", [0.0, 0.0], "Tint", "Hue and saturation of an overall tint"]
// @ART-param: ["lsh", "Shadows", -100, 100, 0, "Luminance"]
// @ART-param: ["lmi", "Midtones", -100, 100, 0, "Luminance"]
// @ART-param: ["lhi", "Highlights", -100, 100, 0, "Luminance"]
// @ART-param: ["lgl", "Global", -100, 100, 0, "Luminance"]
// @ART-param: ["blending", "Blending", 0, 100, 50, "Range"]
// @ART-param: ["balance", "Balance", -100, 100, 0, "Range"]

void ART_main(varying float r, varying float g, varying float b,
              output varying float rout,
              output varying float gout,
              output varying float bout,
              float wsh[2], float wmi[2], float whi[2], float wgl[2],
              int lsh, int lmi, int lhi, int lgl,
              int blending, int balance)
{
    const float sat_r[4] = {wsh[1], wmi[1], whi[1], wgl[1]};
    const float lum_r[4] = {lsh / 100.0, lmi / 100.0, lhi / 100.0, lgl / 100.0};

    bool tint_on = false;
    bool lum_on = false;
    for (int i = 0; i < 4; i = i + 1) {
        if (sat_r[i] > 1e-4) {
            tint_on = true;
        }
        if (lum_r[i] != 0) {
            lum_on = true;
        }
    }

    if (!tint_on && !lum_on) {
        rout = r;
        gout = g;
        bout = b;
    } else {
        float bl = blending / 100.0;
        float ba = balance / 100.0;

        // wheel colours, one per wheel (uniform across pixels)
        float h0[3] = wheel_color(wsh[0], sat_r[0] > 1e-4);
        float h1[3] = wheel_color(wmi[0], sat_r[1] > 1e-4);
        float h2[3] = wheel_color(whi[0], sat_r[2] > 1e-4);
        float h3[3] = wheel_color(wgl[0], sat_r[3] > 1e-4);

        float v_in[3] = {fmax(r, 0), fmax(g, 0), fmax(b, 0)};
        float v_out[3];

        for (int c = 0; c < 3; c = c + 1) {
            float v = v_in[c];

            // Luminance (before the tint), weights at the channel's own value
            if (lum_on) {
                float el = pow(clamp(v, 0, 1), 1.0 / ENC_GAMMA);
                float w0[3] = region_weights(el, bl, ba);
                v = region_luminance(v, w0[0], LUM_D_SHADOW, lum_r[0]);
                v = region_luminance(v, w0[1], LUM_D_MID, lum_r[1]);
                v = region_luminance(v, w0[2], LUM_D_HIGH, lum_r[2]);
                v = global_luminance(v, lum_r[3]);
            }

            // Tint, weights at the post-luminance encoded value
            if (tint_on) {
                float et = pow(clamp(v, 0, 1), 1.0 / ENC_GAMMA);
                float w1[3] = region_weights(et, bl, ba);
                float gain = 1;
                if (sat_r[0] > 1e-4) {
                    float tvs = (1 + MU_SHADOW) * h0[c] - MU_SHADOW;
                    gain = gain * fmax(1 + K_SHADOW * sat_r[0] * w1[0] * tvs,
                                       SHADOW_FLOOR);
                }
                if (sat_r[1] > 1e-4) {
                    float tvm = (1 + MU_MID) * h1[c] - MU_MID;
                    gain = gain * exp2(K_MID * sat_r[1] * w1[1] * tvm);
                }
                if (sat_r[2] > 1e-4) {
                    float tvh = (1 + MU_HIGH) * h2[c] - MU_HIGH;
                    gain = gain * exp2(K_HIGH * sat_r[2] * w1[2] * tvh);
                }
                if (sat_r[3] > 1e-4) {
                    float tvg = (1 + MU_GLOBAL) * h3[c] - MU_GLOBAL;
                    float pin = 1 - pow(clamp(et, 0, 1), GLOBAL_PIN);
                    gain = gain * exp2(K_GLOBAL * sat_r[3] * pin * tvg);
                }
                v = v * gain;
            }
            v_out[c] = v;
        }
        rout = v_out[0];
        gout = v_out[1];
        bout = v_out[2];
    }
}
