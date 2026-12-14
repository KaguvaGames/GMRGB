if (autotest && global.at.shot < 0) // nothing to draw: the tests need the time on a slow computer
{
    draw_set_color(c_white);
    draw_text(40, 40, "GMRGB autotest: " + global.at.suite + "\npass " + string(global.at.pass) + "  fail " + string(global.at.fail));
}
else rd_draw();
