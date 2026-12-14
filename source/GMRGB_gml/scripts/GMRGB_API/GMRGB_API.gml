// ##### extgen :: Auto-generated file do not edit!! #####

// #####################################################################
// # Macros
// #####################################################################

// #####################################################################
// # Enums
// #####################################################################

// #####################################################################
// # Constructors
// #####################################################################

// #####################################################################
// # Codecs
// #####################################################################

// #####################################################################
// # Functions
// #####################################################################

// Skipping function rgb_native_version (no wrapper is required)


// Skipping function rgb_native_last_error (no wrapper is required)


// Skipping function rgb_native_guard_start (no wrapper is required)


/**
 * @param {Real} _slot
 * @param {String} _host
 * @param {Real} _port
 * @param {Id.Buffer} _buffer
 * @param {Real} _size
 * @returns {Bool}
 */
function rgb_native_guard_set(_slot, _host, _port, _buffer, _size)
{
    var __available__ = __GMRGB_is_available();
    if (!__available__) return;

    var __args_buffer__ = __ext_core_get_args_buffer();

    // param: _slot, type: Int32
    if (!is_numeric(_slot)) show_error($"{_GMFUNCTION_} :: _slot expected number", true);
    buffer_write(__args_buffer__, buffer_s32, _slot);

    // param: _host, type: String
    if (!is_string(_host)) show_error($"{_GMFUNCTION_} :: _host expected string", true);
    buffer_write(__args_buffer__, buffer_u32, string_byte_length(_host));
    buffer_write(__args_buffer__, buffer_string, _host);

    // param: _port, type: Int32
    if (!is_numeric(_port)) show_error($"{_GMFUNCTION_} :: _port expected number", true);
    buffer_write(__args_buffer__, buffer_s32, _port);

    // param: _buffer, type: Buffer
    if (!buffer_exists(_buffer)) show_error($"{_GMFUNCTION_} :: _buffer expected Id.Buffer", true);
    __GMRGB_queue_buffer(buffer_get_address(_buffer), buffer_get_size(_buffer));

    // param: _size, type: Int32
    if (!is_numeric(_size)) show_error($"{_GMFUNCTION_} :: _size expected number", true);
    buffer_write(__args_buffer__, buffer_s32, _size);

    var __return_value__ = __rgb_native_guard_set(buffer_get_address(__args_buffer__), buffer_tell(__args_buffer__));

    return bool(__return_value__);
}

// Skipping function rgb_native_guard_stop (no wrapper is required)


// Skipping function rgb_native_guard_running (no wrapper is required)


// Skipping function rgb_native_logitech_load (no wrapper is required)


// Skipping function rgb_native_logitech_init (no wrapper is required)


// Skipping function rgb_native_logitech_target (no wrapper is required)


// Skipping function rgb_native_logitech_lighting (no wrapper is required)


// Skipping function rgb_native_logitech_key (no wrapper is required)


// Skipping function rgb_native_logitech_shutdown (no wrapper is required)


/// @ignore
function __GMRGB_get_decoders()
{
    static __decoders__ = [];
    return __decoders__;
}
/// @ignore
function __GMRGB_is_available()
{
    static __available__ = extension_exists("GMRGB");
    return __available__;
}
// #####################################################################
// # Exports
// #####################################################################

#export rgb_native_guard_set
