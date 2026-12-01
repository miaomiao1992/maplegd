# SCons options for the trimmed Windows client export template (tools/engine_build/build_templates.ps1).
# The game is 2D, Compatibility renderer, English only, online only.

target = "template_release"
production = "yes"
optimize = "size"
lto = "full"

# Subsystems the game never uses.
disable_3d = "yes"
disable_physics_2d = "yes"
disable_physics_3d = "yes"
disable_navigation_2d = "yes"
disable_navigation_3d = "yes"
disable_xr = "yes"

# The Compatibility renderer only (OpenGL 3); no RenderingDevice drivers.
vulkan = "no"
d3d12 = "no"
opengl3 = "yes"

accesskit = "no"
minizip = "no"
brotli = "no"

# Only the modules the game needs.
modules_enabled_by_default = "no"
module_gdscript_enabled = "yes"
module_tilemap_enabled = "yes"
# English only: the fallback text server (no ICU), with FreeType for the engine's default font.
module_text_server_fb_enabled = "yes"
module_freetype_enabled = "yes"
# The default theme's icons are SVG.
module_svg_enabled = "yes"
# Imported textures are lossless WebP; screenshots can be saved as JPG.
module_webp_enabled = "yes"
module_jpg_enabled = "yes"
module_mp3_enabled = "yes"
module_enet_enabled = "yes"
module_mbedtls_enabled = "yes"
