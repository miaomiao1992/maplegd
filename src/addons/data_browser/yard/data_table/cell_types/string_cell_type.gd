# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT
# Vendored from YARD (https://github.com/elliotfontaine/yard-godot, MIT, see LICENSE.txt) for the Data screen;
# changes from upstream are marked "Data screen:".
extends "res://addons/data_browser/yard/data_table/cell_types/text_cell_type.gd"
## Plain string columns. Drawing and value parsing (raw text, as-is) come from
## CellType / TextCellType respectively; this class only adds classification.


static func matches(column: ColumnConfig) -> bool:
	return column.type == TYPE_STRING
