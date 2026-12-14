// ##### extgen :: Auto-generated file do not edit!! #####

#pragma once
#include "core/GMExtUtils.h"

// Internal function used for queueing buffers to native code
GMEXPORT double __EXT_NATIVE__GMRGB_queue_buffer(char* __arg_buffer, double __arg_buffer_length);

GMEXPORT char* __EXT_NATIVE__rgb_native_version();
GMEXPORT char* __EXT_NATIVE__rgb_native_last_error();
GMEXPORT double __EXT_NATIVE__rgb_native_guard_start();
GMEXPORT double __EXT_NATIVE__rgb_native_guard_set(char* __arg_buffer, double __arg_buffer_length);
GMEXPORT double __EXT_NATIVE__rgb_native_guard_stop(double send);
GMEXPORT double __EXT_NATIVE__rgb_native_guard_running();
GMEXPORT double __EXT_NATIVE__rgb_native_logitech_load(char* path);
GMEXPORT double __EXT_NATIVE__rgb_native_logitech_init(char* name);
GMEXPORT double __EXT_NATIVE__rgb_native_logitech_target(double devices);
GMEXPORT double __EXT_NATIVE__rgb_native_logitech_lighting(double red, double green, double blue);
GMEXPORT double __EXT_NATIVE__rgb_native_logitech_key(double key, double red, double green, double blue);
GMEXPORT double __EXT_NATIVE__rgb_native_logitech_shutdown();

