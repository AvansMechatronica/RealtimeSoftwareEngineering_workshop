#!/usr/bin/env python3
"""Schrijft maglev.kicad_pro met netklassen (Default 0,4 mm, Vermogen 1,2 mm)."""
import json, sys
D = sys.argv[1] if len(sys.argv) > 1 else '.'
def nc(name, clr, tw, vd, vdr):
    return {"name": name, "clearance": clr, "track_width": tw, "via_diameter": vd, "via_drill": vdr,
            "diff_pair_gap": 0.25, "diff_pair_via_gap": 0.25, "diff_pair_width": 0.2,
            "microvia_diameter": 0.3, "microvia_drill": 0.1, "bus_width": 12, "line_style": 0,
            "wire_width": 6, "pcb_color": "rgba(0, 0, 0, 0.000)", "schematic_color": "rgba(0, 0, 0, 0.000)"}
pro = {
  "board": {"design_settings": {"defaults": {}, "rules": {"min_clearance": 0.2, "min_track_width": 0.25,
            "min_via_diameter": 0.8, "min_through_hole_diameter": 0.4, "min_copper_edge_clearance": 0.5,
            "min_hole_clearance": 0.25, "min_hole_to_hole": 0.25, "min_silk_clearance": 0.0},
            "rule_severities": {"silk_overlap": "ignore", "silk_over_copper": "ignore", "silk_edge_clearance": "ignore",
                                "lib_footprint_issues": "ignore", "lib_footprint_mismatch": "ignore"}}},
  "meta": {"filename": "maglev.kicad_pro", "version": 1},
  "net_settings": {"classes": [nc("Default", 0.3, 0.4, 1.0, 0.5), nc("Vermogen", 0.4, 1.2, 1.4, 0.8)],
                   "meta": {"version": 3},
                   "netclass_patterns": [{"netclass": "Vermogen", "pattern": p} for p in ["+12V", "GND", "/DRAIN", "/SRC"]]},
  "pcbnew": {"last_paths": {}, "page_layout_descr_file": ""},
  "schematic": {"legacy_lib_dir": "", "legacy_lib_list": []},
  "sheets": [], "text_variables": {}
}
json.dump(pro, open(f'{D}/maglev.kicad_pro', 'w'), indent=2)
