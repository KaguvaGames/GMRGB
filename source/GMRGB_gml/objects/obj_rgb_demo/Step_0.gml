if (crash != "") rgb_crash_step();
if (autotest && global.at.shot < 0) rgb_autotest_step(); // the tests paint on their own
else
{
    if (autotest) rgb_autotest_step();
    rd_step();
}
