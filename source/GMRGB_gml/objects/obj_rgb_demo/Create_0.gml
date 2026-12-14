/// GMRGB demo. GMRGB_AUTOTEST=1 (or -rgb_autotest) runs the autotest, GMRGB_CRASH=<port> the crash test; see scr_rgb_autotest
autotest = environment_get_variable("GMRGB_AUTOTEST") != "";
for (var _i = 0; _i <= parameter_count(); _i++) if (parameter_string(_i) == "-rgb_autotest") autotest = true;
crash = environment_get_variable("GMRGB_CRASH");
rd_begin();
if (crash != "") rgb_crash_begin(real(crash));
else if (autotest) rgb_autotest_begin();
else rd_start(false);
