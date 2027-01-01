theme:
let
  colors = import ./colors/${theme}.nix { };
in
{
  inherit colors;
  # Edge Dark's base01 and base02 are text shades, not usable surfaces.
  popupBackground = if theme == "edge-dark" then colors.base03 else colors.base01;
  focusBackground = if theme == "edge-dark" then colors.base03 else colors.base02;
}
