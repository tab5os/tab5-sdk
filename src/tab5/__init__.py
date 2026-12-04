"""Tab5OS app SDK: the `tab5` command and the files it ships (types, template)."""

__version__ = "0.2.0"

# The Tab5OS app API level this SDK's types and checks describe. Firmware
# without API levels (everything before tab5os plan F1) is level 1. Level 2
# (Nov 29, 2026) adds window resize, ui.image, file handlers and tb.apps.open.
API_LEVEL = 5   # 3: ui.terminal, tb.ssh, tb.tailscale, ui.field{password}; 4: ui.picture, c:image, ranged fs.read; 5: extended widgets, grid_view, rich list, tb.buf/dsp/json/zlib/crypto/worker
