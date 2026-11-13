# README

This repository contains a list of [custom CTL scritps](https://artraweditor.github.io/Luts) plugins for the [ART](https://artraweditor.github.io) raw processor.

## Installation in ART

Each script can be loaded as a LUT in ART. In order to make it available automatically, it can simply be copied to the `ctlscripts` directory in the ART config folder (e.g. on Linux that would be `$HOME/.config/ART/ctlscripts`).
Note that many of the scripts depend also on the `_artlib.ctl` auxiliary library, so make sure to copy also that when installing.

## License

[GNU GPLv3](https://www.gnu.org/licenses/gpl-3.0.html)

## Available scripts

- `colormix.ctl`: mixes a user-selected RGB color with the image, using
  various blending modes

- `density.ctl`: increase saturation while also lowering luminance, emulating
  ["film density" filters available for some video editors](https://filmmakingelements.com/davinci-resolve-color-density-dctl/)

- `fattoni.ctl`: Fat Toni applies split toning to monochrome or color images through independent hue and saturation controls for highlights, shadows, and an optional base "paper" tint. Its mixing controls let you shape how those tones blend across the tonal range by adjusting the midpoint, tonal separation, and overall contrast.

- `gamutcompress.ctl`: gamut compression using [the ACES method](https://github.com/jedypod/gamut-compress)

- `hueeq.ctl`: adjust the hue, saturation or luminance of each pixel
  according to its hue

- `lumeq.ctl`: adjust the hue, saturation or luminance of each pixel
  according to its luminance

- `odt.ctl`: ART's take on tone mapping from scene to display

- `posterize.ctl`: simulates a posterization effect given by reducing the bit
  depth of the image

- `sateq.ctl`: adjust the hue, saturation or luminance of each pixel
  according to its saturation

- `siliconbonk.ctl` Silicon Bonk converts color images to black and white using lens-filter-style hue/luminance separation, a film-like midpoint/contrast curve, and polynomial highlight/shadow protection to prevent clipping. It also lets you blend original saturation back into the monochrome result for subtle residual color effects.

- `submix.ctl`: mixes a user-selected RGB color with the image
  [in a subtractive manner](http://scottburns.us/subtractive-color-mixture/)
  (i.e. as if the two colors were mixed like paint colors)

- `tetrahsl.ctl`:
  [color warping by means of tetrahedral division of the RGB color cube](https://drive.google.com/file/d/1h5BE2qGgxyKpEMC3hM1brolZkv28vagz/view?usp=sharing),
  using a HSL interface

- `tetrargb.ctl`: tetrahedral color warping using the original RGB interface

- `tinteq.ctl`: add a color cast to each pixel according to its luminance

- `videograding.ctl`: primary colour grading in log space (ACEScct) with
  the classic lift/gamma/gain controls (each with a hue/saturation colour cast
  and a luminance adjuster), plus global offset, contrast (with pivot) and
  saturation

- `wbchmix.ctl`: white balance and RGB primaries correction
