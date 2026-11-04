<?php
/**
 * Plugin Name: Portal UI
 * Description: Hides the language switcher on the login/registration screens; the portal is Russian-only.
 */
add_filter('login_display_language_dropdown', '__return_false');
