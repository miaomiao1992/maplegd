# SPDX-FileCopyrightText: 2025-2026, Elliot Fontaine <yard-godot@elliotfontaine.anonaddy.com>
# SPDX-FileCopyrightText: 2026-present, YARD contributors (see AUTHORS.md)
#
# SPDX-License-Identifier: MIT
# Vendored from YARD (https://github.com/elliotfontaine/yard-godot, MIT, see LICENSE.txt) for the Data screen;
# changes from upstream are marked "Data screen:".
# The vendored subset of YARD's namespace.gd.

const Compat := preload("res://addons/data_browser/yard/compat.gd")
const ClassUtils := preload("res://addons/data_browser/yard/class_utils.gd")
const EditorThemeUtils := preload("res://addons/data_browser/yard/editor_theme_utils.gd")
const AnyIcon := preload("res://addons/data_browser/yard/any_icon.gd")
const YardLogger := preload("res://addons/data_browser/yard/yard_logger.gd")

const DataTable := preload("res://addons/data_browser/yard/data_table/data_table.gd")
const ColumnConfig := preload("res://addons/data_browser/yard/data_table/column_config.gd")
const CellStyle := preload("res://addons/data_browser/yard/data_table/cell_style.gd")
const CellType := preload("res://addons/data_browser/yard/data_table/cell_types/cell_type.gd")
const StringCellType := preload("res://addons/data_browser/yard/data_table/cell_types/string_cell_type.gd")
const NumericCellType := preload("res://addons/data_browser/yard/data_table/cell_types/numeric_cell_type.gd")
