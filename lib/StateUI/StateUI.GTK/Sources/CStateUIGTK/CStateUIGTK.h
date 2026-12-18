// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// GTK 4 and libadwaita, as Swift imports them - and GLib's watch of a file descriptor: the C module of the host and
// of an application's GTK head.
#include <adwaita.h>
#include <glib-unix.h>

// GLib marks its flags as flag enumerations from 2.86, which Swift then imports as option sets naming their members
// itself - G_SIGNAL_MATCH_DATA is no longer in scope. The flags Swift passes stand here under one name on every GLib.
static const GApplicationFlags STATEUI_APPLICATION_HANDLES_OPEN = G_APPLICATION_HANDLES_OPEN;
static const GApplicationFlags STATEUI_APPLICATION_NON_UNIQUE = G_APPLICATION_NON_UNIQUE;
static const GSignalMatchType STATEUI_SIGNAL_MATCH_ID = G_SIGNAL_MATCH_ID;
static const GSignalMatchType STATEUI_SIGNAL_MATCH_DATA = G_SIGNAL_MATCH_DATA;
static const GDBusProxyFlags STATEUI_DBUS_PROXY_FLAGS_NONE = G_DBUS_PROXY_FLAGS_NONE;
static const GDBusProxyFlags STATEUI_DBUS_PROXY_FLAGS_DO_NOT_AUTO_START = G_DBUS_PROXY_FLAGS_DO_NOT_AUTO_START;
static const GFileTest STATEUI_FILE_TEST_IS_REGULAR = G_FILE_TEST_IS_REGULAR;
static const GFileCreateFlags STATEUI_FILE_CREATE_NONE = G_FILE_CREATE_NONE;
static const gint STATEUI_IO_ERROR_NOT_FOUND = G_IO_ERROR_NOT_FOUND;
static const gint STATEUI_IO_ERROR_PERMISSION_DENIED = G_IO_ERROR_PERMISSION_DENIED;
static const GLogLevelFlags STATEUI_LOG_LEVEL_MESSAGE = G_LOG_LEVEL_MESSAGE;
static const GIOCondition STATEUI_IO_IN = G_IO_IN;
static const GBindingFlags STATEUI_BINDING_BIDIRECTIONAL = G_BINDING_BIDIRECTIONAL;
static const GBindingFlags STATEUI_BINDING_SYNC_CREATE = G_BINDING_SYNC_CREATE;
