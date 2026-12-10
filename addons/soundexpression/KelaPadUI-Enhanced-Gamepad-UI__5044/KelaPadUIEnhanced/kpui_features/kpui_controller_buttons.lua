local KelaPadUI = KelaPadUI

local kpuiPS5ButtonMap = {}

-- Xbox to PS5 redirect mappings
local xboxToPs5Redirects = {
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_right_trigger_hold_jp.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_right_trigger_hold_jp.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_ls_hold_jp.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_ls_hold_jp.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_right_trigger_hold_greyedout_ru.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_right_trigger_hold_greyedout_ru.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_view_button_hold_jp.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_touchpad_hold_jp.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_rs_hold_fr.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_rs_hold_fr.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_view_button_hold_greyedout_de.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_touchpad_hold_greyedout_de.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_a_hold_greyedout_ru.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_x_hold_greyedout_ru.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_menu_button_hold.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_options_hold.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_right_trigger_hold_ru.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_right_trigger_hold_ru.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_ls_hold.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_ls_hold.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_view_button_hold_fr.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_touchpad_hold_fr.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_dpad_right_hold_en.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_dpad_right_hold_en.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_dpad_down_hold_ru.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_dpad_down_hold_ru.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_dpad_down_hold_greyedout_en.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_dpad_down_hold_greyedout_en.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_right_trigger_hold_greyedout_en.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_right_trigger_hold_greyedout_en.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_dpad_up_hold_greyedout_fr.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_dpad_up_hold_greyedout_fr.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_b_hold.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_circle_hold.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_left_shoulder_hold_ru.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_left_shoulder_hold_ru.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_hold_lt_press_rt_en.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_hold_l2_press_r2_en.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_left_shoulder_hold_greyedout_ru.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_left_shoulder_hold_greyedout_ru.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_menu_button_hold_ru.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_options_hold_ru.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_rightarrow_down_hold.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_options_hold.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_dpad_right_hold_greyedout_de.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_dpad_right_hold_greyedout_de.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_left_shoulder_hold_greyedout_en.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_left_shoulder_hold_greyedout_en.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_dpad_right_hold_fr.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_dpad_right_hold_fr.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_dpaddown_hold_rs.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_dpaddown_hold_rs.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_dpad_down_hold_greyedout_de.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_dpad_down_hold_greyedout_de.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_dpad_up_hold_ru.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_dpad_up_hold_ru.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_a_hold_greyedout_fr.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_x_hold_greyedout_fr.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_x_hold_en.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_square_hold_en.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_lbrt.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_l1r2.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_lbdpadleft.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_l1dpadleft.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_menu_button_hold_greyedout_jp.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_options_hold_greyedout_jp.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_dpad_left_hold_jp.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_dpad_left_hold_jp.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_lb.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_l1.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_a_hold_jp.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_x_hold_jp.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_ls_slide.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_ls_slide.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_dpad_left_hold_de.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_dpad_left_hold_de.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_right_shoulder_hold_greyedout_fr.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_right_shoulder_hold_greyedout_fr.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_ltx.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_l2square.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_y_hold_fr.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_triangle_hold_fr.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_menu_button_hold_greyedout_en.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_options_hold_greyedout_en.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_lt.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_l2.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_view_button_hold_de.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_touchpad_hold_de.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_y_hold_de.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_triangle_hold_de.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_y_hold_ru.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_triangle_hold_ru.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_ls_scroll.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_ls_scroll.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_ltb.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_l2circle.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_hold_lt_press_rt_ru.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_hold_l2_press_r2_ru.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_right_trigger_hold_greyedout_jp.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_right_trigger_hold_greyedout_jp.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_a_hold_fr.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_x_hold_fr.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_rt_hold.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_r2_hold.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_hold_lt_press_rt_fr.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_hold_l2_press_r2_fr.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_ls_down.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_ls_down.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_y_hold_en.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_triangle_hold_en.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_dpad_left_hold_ru.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_dpad_left_hold_ru.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_menu_button_hold_en.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_options_hold.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_lt_dim.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_l2_dim.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_du.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_dpadup.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_rs_down.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_rs_down.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_ls_hold_ru.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_ls_hold_ru.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_y_hold_greyedout_jp.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_triangle_hold_greyedout_jp.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_leftarrowrightarrow.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_trackpadoptions.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_dpad_up_hold_jp.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_dpad_up_hold_jp.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_dpad_down_hold_greyedout_jp.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_dpad_down_hold_greyedout_jp.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_y.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_triangle.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_lbrb.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_l1r1.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_ls_hold_fr.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_ls_hold_fr.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_dpadleft.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_dpadleft.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_dpadleft_hold.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_dpadleft_hold.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_right_shoulder_hold_greyedout_de.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_right_shoulder_hold_greyedout_de.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_view_button_hold_greyedout_ru.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_touchpad_hold_greyedout_ru.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_lta.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_l2x.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_dpad_right_hold_greyedout_ru.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_dpad_right_hold_greyedout_ru.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_rs_click.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_rs_click.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_lby.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_l1triangle.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_b_hold_fr.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_circle_hold_fr.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_a_hold_greyedout_de.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_x_hold_greyedout_de.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_hold_lt_press_rt_jp.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_hold_l2_press_r2_jp.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_ls_left.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_ls_left.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_view_button_hold_ru.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_touchpad_hold_ru.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_menu_button_hold_greyedout_de.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_options_hold_greyedout_de.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_rb_hold.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_r1_hold.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_y_hold_jp.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_triangle_hold_jp.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_right_trigger_hold.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_right_trigger_hold.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_dpadright_hold.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_dpadright_hold.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_dpad_right_hold_greyedout_jp.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_dpad_right_hold_greyedout_jp.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_rs_hold.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_rs_hold.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_menu_button_hold_greyedout_ru.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_options_hold_greyedout_ru.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_x_hold_jp.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_square_hold_jp.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_right_trigger_hold_greyedout_fr.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_right_trigger_hold_greyedout_fr.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_ls_right.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_ls_right.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_lbb.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_l1circle.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_b_hold_de.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_circle_hold_de.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_dpad_down_hold_jp.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_dpad_down_hold_jp.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_ls_hold_en.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_ls_hold_en.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_dpad_right_hold.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_dpad_right_hold.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_left_shoulder_hold_jp.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_left_shoulder_hold_jp.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_dpadrightb.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_dpadrightcircle.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_left_shoulder_hold_de.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_left_shoulder_hold_de.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_dpad_right_hold_jp.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_dpad_right_hold_jp.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_dpad_down_hold_greyedout_fr.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_dpad_down_hold_greyedout_fr.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_left_trigger_hold_greyedout_de.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_left_trigger_hold_greyedout_de.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_lsrs_press.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_lsrs_press.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_b_hold_ru.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_circle_hold_ru.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_dpad_down_hold_en.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_dpad_down_hold_en.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_left_trigger_hold_ru.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_left_trigger_hold_ru.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_dpadright.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_dpadright.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_rs_slide_scroll.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_rs_slide_scroll.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_dpadup_hold.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_dpadup_hold.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_view_button_hold_greyedout_en.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_touchpad_hold_greyedout_en.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_lbrs_press.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_l1rs_press.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_dpad_down_hold_de.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_dpad_down_hold_de.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_dpad_right_hold_greyedout_en.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_dpad_right_hold_greyedout_en.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_dpad_right_hold_de.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_dpad_right_hold_de.dds"},
    {"/esoui/art/buttons/gamepad/xbox/console_art_xb1.dds", "/esoui/art/buttons/gamepad/ps5/console_art_ps5.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_view_button_hold_en.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_touchpad_hold_en.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_left_shoulder_hold_greyedout_jp.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_left_shoulder_hold_greyedout_jp.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_left_trigger_hold_greyedout_en.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_left_trigger_hold_greyedout_en.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_rb.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_r1.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_lbx.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_l1square.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_hold_lt_press_rt_de.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_hold_l2_press_r2_de.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_x_hold_greyedout_fr.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_square_hold_greyedout_fr.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_left_trigger_hold.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_left_trigger_hold.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_lba.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_l1x.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_dpad_up_hold_greyedout_jp.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_dpad_up_hold_greyedout_jp.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_b_hold_greyedout_en.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_circle_hold_greyedout_en.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_y_hold_greyedout_ru.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_triangle_hold_greyedout_ru.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_right_trigger_hold_de.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_right_trigger_hold_de.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_ls_slide_scroll.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_ls_slide_scroll.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_ls_press.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_ls_press.dds"},
    {"/esoui/art/buttons/gamepad/xbox/rightarrow_down.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_options.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_y_hold_greyedout_fr.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_triangle_hold_greyedout_fr.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_rs_hold_en.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_rs_hold_en.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_y_hold_greyedout_en.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_triangle_hold_greyedout_en.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_right_shoulder_hold_fr.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_right_shoulder_hold_fr.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_rs_right.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_rs_right.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_menu_button_hold_fr.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_options_hold.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_ls_up.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_ls_up.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_hold_lt_press_rt.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_hold_l2_press_r2.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_b_hold_greyedout_ru.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_circle_hold_greyedout_ru.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_a_hold_greyedout_en.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_x_hold_greyedout_en.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_dpad_up_hold_greyedout_de.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_dpad_up_hold_greyedout_de.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_left_trigger_hold_fr.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_left_trigger_hold_fr.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_right_trigger_hold_fr.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_right_trigger_hold_fr.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_view_button_hold_greyedout_jp.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_touchpad_hold_greyedout_jp.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_rs_press.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_rs_press.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_leftarrow_down_hold.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_touchpad_hold.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_b_hold_jp.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_circle_hold_jp.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_dpad_right_hold_greyedout_fr.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_dpad_right_hold_greyedout_fr.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_rs_left.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_rs_left.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_b_hold_greyedout_fr.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_circle_hold_greyedout_fr.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_right_trigger_hold_en.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_right_trigger_hold_en.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_left_shoulder_hold_fr.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_left_shoulder_hold_fr.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_rs_menu.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_options.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_left_trigger_hold_greyedout_jp.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_left_trigger_hold_greyedout_jp.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_left_shoulder_hold_en.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_left_shoulder_hold_en.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_a_hold_en.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_x_hold_en.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_x_hold.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_square_hold.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_x.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_square.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_menu_button_hold_de.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_options_hold.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_a_hold_greyedout_jp.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_x_hold_greyedout_jp.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_rt.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_r2.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_ls_click.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_ls_click.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_left_shoulder_hold_greyedout_de.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_left_shoulder_hold_greyedout_de.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_ls_hold_de.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_ls_hold_de.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_left_trigger_hold_de.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_left_trigger_hold_de.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_dpaddown_hold.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_dpaddown_hold.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_dpad_left_hold_greyedout_de.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_dpad_left_hold_greyedout_de.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_dpad_down_hold_fr.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_dpad_down_hold_fr.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_right_shoulder_hold_greyedout_ru.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_right_shoulder_hold_greyedout_ru.dds"},
    {"/esoui/art/buttons/gamepad/xbox/leftarrow_down.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_trackpad_press.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_a.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_x.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_view_button_hold_greyedout_fr.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_touchpad_hold_greyedout_fr.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_dpad.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_dpad.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_b_hold_greyedout_de.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_circle_hold_greyedout_de.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_x_hold_greyedout_en.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_square_hold_greyedout_en.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_x_hold_ru.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_square_hold_ru.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_lsrs_click.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_lsrs_click.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_dpad_up_hold_fr.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_dpad_up_hold_fr.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_rbx.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_r1square.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_b_hold_en.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_circle_hold_en.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_rs_slide.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_rs_slide.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_x_hold_greyedout_jp.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_square_hold_greyedout_jp.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_right_shoulder_hold_greyedout_jp.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_right_shoulder_hold_greyedout_jp.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_rt_dim.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_r2_dim.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_right_shoulder_hold_en.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_right_shoulder_hold_en.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_rba.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_r1x.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_left_trigger_hold_en.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_left_trigger_hold_en.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_y_hold_greyedout_de.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_triangle_hold_greyedout_de.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_dpad_up_hold_greyedout_en.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_dpad_up_hold_greyedout_en.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_right_trigger_hold_greyedout_de.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_right_trigger_hold_greyedout_de.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_dpad_up_hold_en.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_dpad_up_hold_en.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_dpad_right_hold_ru.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_dpad_right_hold_ru.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_dpad_down_hold.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_dpad_down_hold.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_view_button_hold.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_touchpad_hold.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_dpad_left_hold_fr.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_dpad_left_hold_fr.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_left_shoulder_hold_greyedout_fr.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_left_shoulder_hold_greyedout_fr.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_menu_button_hold_greyedout_fr.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_options_hold_greyedout_fr.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_a_hold_ru.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_x_hold_ru.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_dpad_left_hold.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_dpad_left_hold.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_rs.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_rs.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_dpad_left_hold_en.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_dpad_left_hold_en.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_x_hold_fr.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_square_hold_fr.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_dpad_left_hold_greyedout_fr.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_dpad_left_hold_greyedout_fr.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_dpad_up_hold_greyedout_ru.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_dpad_up_hold_greyedout_ru.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_x_hold_greyedout_ru.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_square_hold_greyedout_ru.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_left_trigger_hold_greyedout_fr.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_left_trigger_hold_greyedout_fr.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_view.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_trackpad_press.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_right_shoulder_hold.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_right_shoulder_hold.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_b_hold_greyedout_jp.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_circle_hold_greyedout_jp.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_menu_button_hold_jp.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_options_hold.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_rby.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_r1triangle.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_dpad_left_hold_greyedout_jp.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_dpad_left_hold_greyedout_jp.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_x_hold_greyedout_de.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_square_hold_greyedout_de.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_lbdpaddown.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_l1dpaddown.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_b.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_circle.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_yb.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_trianglecircle.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_rs_hold_de.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_rs_hold_de.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_a_hold_de.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_x_hold_de.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_a_hold.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_x_hold.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_rs_hold_ru.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_rs_hold_ru.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_rbb.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_r1circle.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_ls.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_ls.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_right_shoulder_hold_jp.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_right_shoulder_hold_jp.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_lsrs.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_lsrs.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_x_hold_de.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_square_hold_de.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_lb_hold.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_l1_hold.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_y_hold.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_triangle_hold.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_rs_hold_jp.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_rs_hold_jp.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_dpad_up_hold_de.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_dpad_up_hold_de.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_dpad_up_hold.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_dpad_up_hold.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_rs_scroll.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_rs_scroll.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_right_shoulder_hold_de.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_right_shoulder_hold_de.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_lbrs_right.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_l1rs_right.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_lty.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_l2triangle.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_dpadup.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_dpadup.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_dpaddown.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_dpaddown.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_left_trigger_hold_jp.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_left_trigger_hold_jp.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_left_trigger_hold_greyedout_ru.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_left_trigger_hold_greyedout_ru.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_lt_hold.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_l2_hold.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_right_shoulder_hold_greyedout_en.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_right_shoulder_hold_greyedout_en.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_left_shoulder_hold.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_left_shoulder_hold.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_dpad_left_hold_greyedout_en.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_dpad_left_hold_greyedout_en.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_ltrt.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_l2r2.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_dpad_down_hold_greyedout_ru.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_dpad_down_hold_greyedout_ru.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_rs_up.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_rs_up.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_dpad_left_hold_greyedout_ru.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_dpad_left_hold_greyedout_ru.dds"},
    {"/esoui/art/buttons/gamepad/xbox/nav_xbone_right_shoulder_hold_ru.dds", "/esoui/art/buttons/gamepad/ps5/nav_ps5_right_shoulder_hold_ru.dds"},
}

local ps5ButtonMapApplied = false

function kpuiPS5ButtonMap:Initialize()
    for _, redirect in ipairs(xboxToPs5Redirects) do
        RedirectTexture(redirect[1], redirect[2])
    end
end

-- There is no API to drop a redirect, so point each Xbox texture back at
-- itself. Redirecting PS5 to Xbox instead would leave the Xbox->PS5 redirect
-- in place and turn real PS5 glyphs into Xbox ones.
function kpuiPS5ButtonMap:Reverse()
    for _, redirect in ipairs(xboxToPs5Redirects) do
        RedirectTexture(redirect[1], redirect[1])
    end
end

function kpuiPS5ButtonMap:SetEnabled(enabled)
    if enabled == ps5ButtonMapApplied then
        return
    end

    if enabled then
        self:Initialize()
    else
        self:Reverse()
    end

    ps5ButtonMapApplied = enabled
    self:RefreshVisibleKeybinds()
end

-- A redirect only applies when a texture is next set, so glyphs already on
-- screen keep the old art. Re-render the keybind strip's key labels: each label
-- keeps the core refresh callback it was registered with, and clearing the text
-- first forces the inline texture to be loaded again through the redirect.
function kpuiPS5ButtonMap:RefreshVisibleKeybinds()
    if not KEYBIND_STRIP or not KEYBIND_STRIP.keybinds then
        return
    end
    for _, button in pairs(KEYBIND_STRIP.keybinds) do
        local keyLabel = type(button) == "userdata" and button.keyLabel
        if keyLabel and keyLabel.updateRegisteredKeybindCallback then
            keyLabel:SetText("")
            keyLabel.updateRegisteredKeybindCallback()
        end
    end
    KEYBIND_STRIP:UpdateAnchors()
end

local KELA_PS5_BUTTON_MAP_CHANGED = "KELA_PS5_BUTTON_MAP_CHANGED"

function KelaPadUI.SetupPS5ButtonMap()
    if KelaPadUI.KelaPS5ButtonMapInitialized then
        return
    end
    KelaPadUI.KelaPS5ButtonMapInitialized = true

    CALLBACK_MANAGER:RegisterCallback(KELA_PS5_BUTTON_MAP_CHANGED, function()
        kpuiPS5ButtonMap:SetEnabled(KelaPadUI.GetSettingBool(KelaPadUI.Setting.SYSTEM, KelaPadUI.Setting.PANEL_FEATURES_PS5_BUTTONS))
    end)

    kpuiPS5ButtonMap:SetEnabled(KelaPadUI.GetSettingBool(KelaPadUI.Setting.SYSTEM, KelaPadUI.Setting.PANEL_FEATURES_PS5_BUTTONS))
end
