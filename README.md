# README

This repository contains a list of [custom CTL scritps](https://artraweditor.github.io/Luts) plugins for the [ART](https://artraweditor.github.io) raw processor.

## Installation in ART

Each script can be loaded as a LUT in ART. In order to make it available automatically, it can simply be copied to the `ctlscripts` directory in the ART config folder (e.g. on Linux that would be `$HOME/.config/ART/ctlscripts`).
Note that many of the scripts depend also on the `_artlib.ctl` auxiliary library, so make sure to copy also that when installing.

## License

[GNU GPLv3](https://www.gnu.org/licenses/gpl-3.0.html)

## Available scripts

- `bwmix.ctl`: black & white conversion with a user-defined mix of the red,
  green and blue channels

- `chmix.ctl`: channel mixer (each output channel is a linear combination of
  the input R, G and B channels)

- `colorbalancergb.ctl`: color balance RGB, adapted from the darktable module of
  the same name (hue shift, vibrance, contrast, and chroma / saturation /
  brilliance grading for shadows, midtones and highlights)

- `colormix.ctl`: mixes a user-selected RGB color with the image, using
  various blending modes

- `density.ctl`: increase saturation while also lowering luminance, emulating
  ["film density" filters available for some video editors](https://filmmakingelements.com/davinci-resolve-color-density-dctl/)

- `expcomp.ctl`: simple exposure compensation (in Ev)

- `fattoni.ctl`: Fat Toni applies split toning to monochrome or color images through independent hue and saturation controls for highlights, shadows, and an optional base "paper" tint. Its mixing controls let you shape how those tones blend across the tonal range by adjusting the midpoint, tonal separation, and overall contrast.

- `gamma.ctl`: gamma/slope curve (forward or reverse), with exponent and
  offset controls

- `gamutcompress.ctl`: gamut compression using [the ACES method](https://github.com/jedypod/gamut-compress)

- `ght.ctl`: [generalised hyperbolic stretch](https://siril.org/tutorials/ghs/),
  ported from Siril, applicable to RGB, luminance or saturation

- `hueeq.ctl`: adjust the hue, saturation or luminance of each pixel
  according to its hue

- `hueeqg.ctl`: graphical (curve-based) version of `hueeq.ctl`: adjust hue,
  saturation or luminance according to the hue of each pixel

- `log.ctl`: conversion between linear and various log encodings (ACEScct,
  ARRI LogC4, RED Log3G10, Sony S-Log3, Fujifilm F-Log2, AgX log2), in both
  directions

- `lrgrading.ctl`: approximation of Lightroom's Color Grading (color wheels for
  shadows, midtones, highlights and global, with blending, balance and
  per-region luminance), operating in linear ProPhoto RGB

- `lrmixer.ctl`: approximation of Lightroom's Color Mixer (hue, saturation and
  luminance sliders for each of 8 color bands, plus global saturation),
  operating in linear ProPhoto RGB

- `lumeq.ctl`: adjust the hue, saturation or luminance of each pixel
  according to its luminance

- `lumeqg.ctl`: graphical (curve-based) version of `lumeq.ctl`: adjust hue,
  saturation or luminance according to the luminance of each pixel

- `odt.ctl`: ART's take on tone mapping from scene to display

- `OpenDRT.ctl`: port of Jed Smith's
  [OpenDRT](https://github.com/jedypod/open-display-transform) display rendering
  transform, with a reduced set of controls

- `OpenDRT-full.ctl`: the same as `OpenDRT.ctl`, but exposing the full set of
  OpenDRT parameters

- `posterize.ctl`: simulates a posterization effect given by reducing the bit
  depth of the image

- `sateq.ctl`: adjust the hue, saturation or luminance of each pixel
  according to its saturation

- `sateqg.ctl`: graphical (curve-based) version of `sateq.ctl`: adjust hue,
  saturation or luminance according to the saturation of each pixel

- `shadowboost.ctl`: lift (or darken) the shadows

- `siliconbonk.ctl` Silicon Bonk converts color images to black and white using lens-filter-style hue/luminance separation, a film-like midpoint/contrast curve, and polynomial highlight/shadow protection to prevent clipping. It also lets you blend original saturation back into the monochrome result for subtle residual color effects.

- `softlight.ctl`: [soft light blending](https://en.wikipedia.org/wiki/Blend_modes#Soft_Light)
  of the image with itself, with a shadows/highlights balance control

- `splittone.ctl`: simple split toning (hue and strength for highlights and
  shadows)

- `submix.ctl`: mixes a user-selected RGB color with the image
  [in a subtractive manner](http://scottburns.us/subtractive-color-mixture/)
  (i.e. as if the two colors were mixed like paint colors)

- `tetrahsl.ctl`:
  [color warping by means of tetrahedral division of the RGB color cube](https://drive.google.com/file/d/1h5BE2qGgxyKpEMC3hM1brolZkv28vagz/view?usp=sharing),
  using a HSL interface

- `tetrargb.ctl`: tetrahedral color warping using the original RGB interface

- `tinteq.ctl`: add a color cast to each pixel according to its luminance

- `tonecurve.ctl`: tone curve

- `totm.ctl`: "The One tone mapper", a tone mapper inspired by
  [AgX](https://github.com/sobotka/AgX), with base curve, per-channel RGB
  curves, brightness, contrast, saturation and white point controls

- `vibrance.ctl`: saturation and vibrance adjustment

- `videograding.ctl`: primary colour grading in log space (ACEScct) with
  the classic lift/gamma/gain controls (each with a hue/saturation colour cast
  and a luminance adjuster), plus global offset, contrast (with pivot) and
  saturation

- `wbchmix.ctl`: white balance and RGB primaries correction
