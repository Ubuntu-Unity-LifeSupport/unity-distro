#!/bin/sh
# generate gvc-enum-types.{h,c} for the harness, with the same glib-mkenums arguments as panels/sound/Makefile.am
# usage: mkenums.sh SOUND_DIR
cd "$1" || exit 1
H="gvc-channel-map.h gvc-mixer-card.h gvc-mixer-control.h gvc-mixer-event-role.h gvc-mixer-sink.h gvc-mixer-sink-input.h gvc-mixer-source.h gvc-mixer-source-output.h gvc-mixer-stream.h gvc-mixer-ui-device.h"
glib-mkenums \
	--fhead "#pragma once\n\n#include <glib-object.h>\n\nG_BEGIN_DECLS\n" \
	--fprod "\n/* enumerations from \"@basename@\" */\n" \
	--vhead "GType @enum_name@_get_type (void) G_GNUC_CONST;\n#define @ENUMPREFIX@_TYPE_@ENUMSHORT@ (@enum_name@_get_type ())\n" \
	--ftail "G_END_DECLS\n" \
	$H > gvc-enum-types.h
glib-mkenums \
	--fhead "#include \"gvc-enum-types.h\"\n\n#define C_ENUM(v) ((gint) v)\n#define C_FLAGS(v) ((guint) v)\n" \
	--fprod "\n/* enumerations from \"@basename@\" */\n#include \"@basename@\"\n" \
	--vhead "GType\n@enum_name@_get_type (void)\n{\n  static gsize gtype_id = 0;\n  static const G@Type@Value values[] = {" \
	--vprod "    { C_@TYPE@ (@VALUENAME@), \"@VALUENAME@\", \"@valuenick@\" }," \
	--vtail "    { 0, NULL, NULL }\n  };\n  if (g_once_init_enter (&gtype_id)) {\n    GType new_type = g_@type@_register_static (g_intern_static_string (\"@EnumName@\"), values);\n    g_once_init_leave (&gtype_id, new_type);\n  }\n  return (GType) gtype_id;\n}\n" \
	$H > gvc-enum-types.c
