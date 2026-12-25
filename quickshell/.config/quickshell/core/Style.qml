pragma Singleton

import QtQuick
import Quickshell

import "../config" as Config

/**
* Style - design tokens
*
* Every dimension, duration and easing the shell uses is named here, so a
* change lands everywhere at once and no component invents its own spacing.
*
* Sizes derive from `uiScale`, which is persisted; durations go through
* duration(), which collapses to 0 when animations are switched off.
*/
Singleton {
  id: root

  // UI scale, persisted via Settings. Every dimension below derives from it,
  // so changing it rescales the whole shell.
  readonly property real uiScale: Config.Config.uiScale

  /**
  * A raw pixel size, scaled with the UI. For the one-off dimensions too specific
  * to earn a named token below - a toggle knob, a status dot, a hairline. Never
  * below 1, so a hairline cannot scale away.
  */
  function px(n) {
    return Math.max(1, Math.round(n * root.uiScale));
  }

  // How long to make a window for a bordered frame of that length. At a fractional scale the
  // window's last pixels are cut off, border and all, unless it covers whole ones: a multiple
  // of 12 does at 1.25, 1.33, 1.5 and 1.67.
  function windowLength(length) {
    return Math.ceil((length + 4) / 12) * 12;
  }

  // A place or length on whole pixels of the screen, or a thin border smears over two.
  function snap(length, pixelRatio) {
    return Math.round(length * pixelRatio) / pixelRatio;
  }

  // === Bar Dimensions ===
  readonly property int islandHeight: Math.round(36 * uiScale)
  // Between an island and the edge of the screen.
  readonly property int islandGap: Math.round(6 * uiScale)
  // What the bar takes of the screen: its islands, that gap, and a sliver on the other
  // side for a lone window, which has no gap of its own.
  readonly property int barHeight: islandGap + islandHeight + Math.round(3 * uiScale)

  // === Panel Dimensions ===
  readonly property int panelWidth: Math.round(400 * uiScale)
  // For panels whose rows carry long text, like the notification centre.
  readonly property int panelWidthWide: Math.round(450 * uiScale)
  // For the System panel, whose rows are tables.
  readonly property int panelWidthLarge: Math.round(640 * uiScale)
  // For the calendar, which has two columns.
  readonly property int panelWidthDouble: Math.round(800 * uiScale)
  readonly property int panelPadding: Math.round(16 * uiScale)

  // === Widget Dimensions ===
  readonly property int widgetSize: Math.round(26 * uiScale)
  readonly property int iconSize: Math.round(18 * uiScale)

  // Widest the focused-window title may get before it elides.
  readonly property int windowTitleMaxWidth: Math.round(320 * uiScale)

  // === Control Dimensions ===
  readonly property int controlHeightS: Math.round(36 * uiScale)
  readonly property int controlHeightM: Math.round(42 * uiScale)
  readonly property int controlHeightL: Math.round(60 * uiScale)

  // === Progress Bars ===
  // M unless it is a dense breakdown (per-core), which takes S.
  readonly property int progressHeightS: px(4)
  readonly property int progressHeightM: px(6)

  // === Sparklines ===
  // Tall enough to read a shape, short enough that four of them fit a panel.
  readonly property int sparklineHeight: px(26)

  // === Empty States ===
  // The icon over an empty list.
  readonly property int emptyIconSize: Math.round(32 * uiScale)

  // === Typography ===
  readonly property string fontFamily: Config.Config.fontFamily

  // === Font Sizes ===
  readonly property real fontXS: 11 * uiScale
  readonly property real fontS: 12 * uiScale
  readonly property real fontM: 13 * uiScale
  readonly property real fontL: 15 * uiScale
  readonly property real fontXL: 20 * uiScale
  readonly property real fontXXXL: 34 * uiScale

  // === Font Weights ===
  readonly property int weightNormal: Font.Normal
  readonly property int weightMedium: Font.Medium
  readonly property int weightBold: Font.Bold

  // === Spacing & Margins ===
  readonly property int spaceXXS: Math.round(2 * uiScale)
  readonly property int spaceXS: Math.round(4 * uiScale)
  readonly property int spaceS: Math.round(8 * uiScale)
  readonly property int spaceM: Math.round(12 * uiScale)
  readonly property int spaceL: Math.round(16 * uiScale)
  readonly property int spaceXL: Math.round(24 * uiScale)

  // === Border Radii ===
  // How much of them the owner wants, from none to all.
  readonly property real cornerShare: ({
      square: 0,
      soft: 0.5
    })[Config.Config.corners] ?? 1
  readonly property int radiusS: Math.round(12 * uiScale * cornerShare)
  readonly property int radiusM: Math.round(16 * uiScale * cornerShare)
  readonly property int radiusL: Math.round(24 * uiScale * cornerShare)
  // What is round whatever the corners: a dot, a switch, a thin track.
  readonly property int radiusFull: 9999

  // For what has round ends: an island, a button in it.
  function pill(height) {
    return height / 2 * root.cornerShare;
  }

  // === Border Widths ===
  readonly property int borderThin: 1

  // === State Layers ===
  // How strongly an interaction state tints the surface underneath it. Used via
  // Theme.stateLayer(), so hover on an accent button and hover on a card are
  // the same strength rather than each call site inventing a number.
  readonly property real opacityHover: 0.08
  readonly property real opacityPressed: 0.14
  readonly property real opacityDisabled: 0.4

  // A colour washed over a surface: light for a selected row or a hovered
  // destructive action, strong where the colour itself has to read - a badge,
  // a status banner, an armed power action.
  readonly property real opacityTint: 0.15
  readonly property real opacityTintStrong: 0.2

  // === Focus ===
  readonly property int focusRingWidth: Math.max(2, Math.round(2 * uiScale))
  readonly property int focusRingOffset: Math.max(2, Math.round(2 * uiScale))

  // === Elevation ===
  // How far a surface floats above the desktop: 1 a tooltip, 2 the bar and the
  // notification popups, 3 the panels and the OSD. Indexed by level so a caller
  // passes one number instead of picking three tokens apart.
  readonly property bool shadowsEnabled: Config.Config.shadowsEnabled

  readonly property var _shadowBlur: [0, 10, 18, 28]
  readonly property var _shadowOffsetY: [0, 2, 3, 6]
  readonly property var _shadowAlpha: [0, 0.22, 0.28, 0.34]

  function shadowBlur(level) {
    return Math.round((root._shadowBlur[level] ?? 0) * uiScale);
  }

  function shadowOffsetY(level) {
    return Math.round((root._shadowOffsetY[level] ?? 0) * uiScale);
  }

  function shadowAlpha(level) {
    return root._shadowAlpha[level] ?? 0;
  }

  /**
  * Transparent space a surface needs around it for its shadow to land in, px.
  *
  * A shadow draws outside the surface, so the *window* has to be bigger than
  * the surface or it clips at the window edge. Windows size themselves through
  * this rather than through a constant, so switching shadows off shrinks every
  * window back to exactly its old geometry instead of leaving dead margins.
  *
  * blur/2 because Qt's blur straddles the edge rather than extending from it.
  */
  function elevationRoom(level) {
    if (!root.shadowsEnabled || level <= 0)
      return 0;
    return Math.ceil(root.shadowBlur(level) / 2) + root.shadowOffsetY(level) + root.spaceXXS;
  }

  // === Animation Durations (ms) ===
  readonly property int animFaster: 75
  readonly property int animFast: 150
  readonly property int animNormal: 250
  readonly property int animSlow: 400

  // === Motion ===
  readonly property bool motionEnabled: Config.Config.motion !== "none"
  // Something that moves by itself to be noticed.
  readonly property bool pulseEnabled: Config.Config.motion === "full"

  /**
  * Length of an animation, honouring the motion setting.
  *
  * Returns 0 rather than skipping the animation, so completion signals still
  * fire and nothing that waits on onFinished stalls.
  */
  function duration(ms) {
    return root.motionEnabled ? Math.round(Config.Config.motion === "less" ? ms / 2 : ms) : 0;
  }

  // === Easing ===
  // Panels and other large surfaces settle without overshoot; overshoot is
  // reserved for small elements popping in, where it reads as liveliness
  // rather than as the layout wobbling.
  readonly property int easeStandard: Easing.OutCubic
  readonly property int easeEnter: Easing.OutBack
  readonly property int easeExit: Easing.InCubic
  readonly property real enterOvershoot: 1.1
  // Symmetric, for something that breathes in and out: StatusDot, WarningOverlay.
  readonly property int easePulse: Easing.InOutQuad

  // === Pop (small things appearing in place: tooltips, OSD) ===
  readonly property int popShowDuration: animFast
  readonly property int popHideDuration: animFaster
  readonly property real popHiddenScale: 0.85

  // === Slide (cards entering from an edge: notification popups) ===
  readonly property int slideShowDuration: animSlow
  readonly property int slideHideDuration: animNormal
  readonly property real slideHiddenScale: 0.8
  readonly property int slideDistance: Math.round(300 * uiScale)

  // One turn of a Spinner.
  readonly property int spinDuration: 1000

  // Stacking order for things that float over panel content (scrollbars,
  // overlays). ScrollArea was hardcoding `z: 100` in two places.
  readonly property int zOverlay: 100

  // === OSD Dimensions ===
  readonly property int osdWidth: Math.round(280 * uiScale)
  readonly property int osdHeight: Math.round(56 * uiScale)
  readonly property int osdMargin: Math.round(24 * uiScale)
}
