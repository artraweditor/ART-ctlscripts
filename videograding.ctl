// @ART-label: "Video grading (lift/gamma/gain)"
// @ART-description: "Primary colour grading in log space (ACEScct) with the classic lift/gamma/gain controls (each with a hue/saturation colour cast and a luminance adjuster), plus global offset, contrast (with pivot) and saturation."
// @ART-author: "Alberto Griggio"
// @ART-license: "GPL-3.0-or-later"
// @ART-colorspace: "rec2020"

// Primary colour grading in log space, with the lift/gamma/gain controls found
// in video grading applications, plus global offset, contrast and saturation.
//
// Lift, gamma, gain and offset each have
//
//  - a hue/saturation adjuster, giving the colour cast to apply. The hue is
//    the hue angle in JzAzBz (the same as ART's "H" guide) and the saturation
//    is in [0, 1], where 1 is a strongly saturated colour (cz = 1 /
//    ART_GUIDE_C_SCALE). The cast is normalised so that it does not change the
//    luminance of the pixels;
//  - a luminance adjuster, applied equally to all the channels.
//
// Each pixel is first encoded with the ACEScct log curve (applied to each
// channel; it is a log2 curve with a linear toe, so that it is defined for
// black and negative values) and rescaled, so that black is 0 and linear 1.0
// is 1 (middle grey, 0.18, is ~0.71). Then, for each channel of the encoded
// value x, with c = lum + t (t is the per-channel colour cast of the control,
// 0 if its saturation is 0), the steps below are applied in order:
//
//  - offset:   x = x + 0.1 * c_offset. In a log encoding, adding a constant is
//              an exposure/colour balance change that is uniform across the
//              tonal range (like "printer lights"). 1 is ~0.84 stops
//  - lift:     x = x + a_lift * (1 - x), with a_lift = 0.1 * c_lift. Moves
//              black, keeping the white (x = 1) fixed
//  - gain:     x = x * (1 + 0.25 * c_gain). Scales the encoded range, keeping
//              black fixed
//  - gamma:    x = x^(1 / g), with g = 2^(0.5 * c_gamma). Bends the midtones,
//              keeping black and white fixed. Positive values are brighter
//  - contrast: x = pivot + (x - pivot) * 2^contrast, where the pivot is a
//              (linear) value that is left unchanged, by default middle grey
//  - saturation: each channel is scaled about the (encoded) luminance by the
//              saturation factor
//
// (the formula for lift, gain and gamma is the classic one:
// (gain * (x + lift * (1 - x)))^(1 / gamma), as used e.g. in Nuke's Grade node
// and in MLT). Finally, the result is converted back to linear light. As in
// most grading tools, lift, gain and gamma all affect the whole tonal range,
// with a different emphasis: shadows, highlights and midtones respectively.

import "_artlib";

// @ART-param: ["lift_color", "Colour", [0.0, 0.0], "Lift", "Colour cast for the shadows"]
// @ART-param: ["lift_lum", "Luminance", -1.0, 1.0, 0.0, 0.01, "Lift", "Make the shadows brighter or darker (moves black, keeps white)"]
// @ART-param: ["gamma_color", "Colour", [0.0, 0.0], "Gamma", "Colour cast for the midtones"]
// @ART-param: ["gamma_lum", "Luminance", -1.0, 1.0, 0.0, 0.01, "Gamma", "Make the midtones brighter or darker"]
// @ART-param: ["gain_color", "Colour", [0.0, 0.0], "Gain", "Colour cast for the highlights"]
// @ART-param: ["gain_lum", "Luminance", -1.0, 1.0, 0.0, 0.01, "Gain", "Make the highlights brighter or darker (scales the signal, keeps black)"]
// @ART-param: ["offset_color", "Colour", [0.0, 0.0], "Offset", "Colour cast for the whole image"]
// @ART-param: ["offset_lum", "Luminance", -1.0, 1.0, 0.0, 0.01, "Offset", "Make the whole image brighter or darker"]
// @ART-param: ["contrast", "Contrast", -1.0, 1.0, 0.0, 0.01, "Contrast and saturation"]
// @ART-param: ["pivot", "Pivot", 0.01, 1.0, 0.18, 0.01, "Contrast and saturation", "The (linear) value left unchanged by the contrast. The default is middle grey"]
// @ART-param: ["saturation", "Saturation", 0.0, 2.0, 1.0, 0.01, "Contrast and saturation"]

const float offset_amount = 0.1;
const float lift_amount = 0.1;
const float gain_amount = 0.25;
const float gamma_amount = 0.5;
const float cast_strength = 0.5;

// the lightness (Jz) at which the colour casts are computed
const float ref_jz = rgb2jzczhz(18.0, 18.0, 18.0)[0];


// ACEScct curve and its inverse
float acescct_enc(float x)
{
    if (x <= 0.0078125) {
        return 10.5402377416545 * x + 0.0729055341958355;
    }
    return (log2(x) + 9.72) / 17.52;
}


float acescct_dec(float y)
{
    if (y <= 0.155251141552511) {
        return (y - 0.0729055341958355) / 10.5402377416545;
    }
    return exp2(y * 17.52 - 9.72);
}


// the ACEScct values of black and of linear 1.0: the encoded values are
// rescaled to map them to 0 and 1
const float enc_black = 0.0729055341958355;
const float enc_white = (log2(1.0) + 9.72) / 17.52;
const float enc_scale = enc_white - enc_black;

float to_grade(float lin)
{
    return (acescct_enc(lin) - enc_black) / enc_scale;
}


float from_grade(float x)
{
    return acescct_dec(x * enc_scale + enc_black);
}


// the cast as a per-channel offset of a neutral colour, normalised so that
// it does not change the luminance
float[3] color_cast(float huesat[2])
{
    float t[3] = {0.0, 0.0, 0.0};
    if (huesat[1] > 0.0) {
        float jch[3] = {ref_jz, huesat[1] / ART_GUIDE_C_SCALE, huesat[0]};
        float rgb[3] = jzczhz2rgb(jch);
        for (int i = 0; i < 3; i = i+1) {
            rgb[i] = fmax(rgb[i], 0.0);
        }
        float l = luminance(rgb[0], rgb[1], rgb[2]);
        if (l > 1e-6) {
            for (int i = 0; i < 3; i = i+1) {
                t[i] = cast_strength * (rgb[i] / l - 1.0);
            }
        }
    }
    return t;
}


void ART_main(varying float r, varying float g, varying float b,
              output varying float rout, output varying float gout,
              output varying float bout,
              float lift_color[2] = {0.0, 0.0}, float lift_lum = 0.0,
              float gamma_color[2] = {0.0, 0.0}, float gamma_lum = 0.0,
              float gain_color[2] = {0.0, 0.0}, float gain_lum = 0.0,
              float offset_color[2] = {0.0, 0.0}, float offset_lum = 0.0,
              float contrast = 0.0, float pivot = 0.18,
              float saturation = 1.0)
{
    float tl[3] = color_cast(lift_color);
    float tg[3] = color_cast(gamma_color);
    float tn[3] = color_cast(gain_color);
    float to[3] = color_cast(offset_color);
    float in[3] = {r, g, b};
    float x[3];

    const float pivot_x = to_grade(pivot);
    const float contrast_f = pow(2.0, contrast);

    for (int i = 0; i < 3; i = i+1) {
        float v = to_grade(fmax(in[i], 0.0));
        v = v + offset_amount * (offset_lum + to[i]);
        v = v + lift_amount * (lift_lum + tl[i]) * (1.0 - v);
        v = v * (1.0 + gain_amount * (gain_lum + tn[i]));
        if (v > 0.0) {
            v = pow(v, 1.0 / pow(2.0, gamma_amount * (gamma_lum + tg[i])));
        }
        v = pivot_x + (v - pivot_x) * contrast_f;
        x[i] = v;
    }

    // saturation, about the luminance of the encoded values
    const float lx = luminance(x[0], x[1], x[2]);
    rout = from_grade(lx + (x[0] - lx) * saturation);
    gout = from_grade(lx + (x[1] - lx) * saturation);
    bout = from_grade(lx + (x[2] - lx) * saturation);
}
