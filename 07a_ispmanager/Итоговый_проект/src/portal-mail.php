<?php
/**
 * Plugin Name: Учебный портал — подтверждение почты и уведомления
 * Description: Email verification for newly registered learners and teacher announcements.
 * Version: 1.0.0
 */
defined('ABSPATH') || exit;

function sys62_pending($user) {
    return $user instanceof WP_User
        && !user_can($user, 'manage_options')
        && get_user_meta($user->ID, '_sys62_pending', true) === '1';
}

add_action('user_register', function ($user_id) {
    update_user_meta($user_id, '_sys62_pending', '1');
});

add_filter('wp_new_user_notification_email', function ($email, $user, $blogname) {
    if (!sys62_pending($user)) {
        return $email;
    }
    $token = bin2hex(random_bytes(32));
    update_user_meta($user->ID, '_sys62_token_hash', hash('sha256', $token));
    update_user_meta($user->ID, '_sys62_token_expires', time() + DAY_IN_SECONDS);
    $url = add_query_arg(array('portal_verify' => $user->ID, 'token' => $token), home_url('/'));
    $email['subject'] = 'Подтвердите почту — SelectAds Learn';
    $email['message'] = "Здравствуйте!\n\nПодтвердите адрес электронной почты:\n" . $url
        . "\n\nСсылка действует 24 часа. После подтверждения задайте пароль."
        . "\nДо подтверждения вход в учебный портал закрыт.\n"
        . "Если вы не регистрировались, просто проигнорируйте письмо.\n";
    return $email;
}, 10, 3);

add_filter('wp_authenticate_user', function ($user) {
    if (sys62_pending($user)) {
        return new WP_Error('email_unverified', 'Сначала подтвердите почту по ссылке из письма.');
    }
    return $user;
}, 99);

// Also reject cookies issued directly by an LMS registration handler.
add_filter('send_auth_cookies', function ($send, $expire, $expiration, $user_id) {
    return $send && !sys62_pending(get_user_by('id', $user_id));
}, 99, 4);
add_filter('determine_current_user', function ($user_id) {
    return $user_id && sys62_pending(get_user_by('id', $user_id)) ? 0 : $user_id;
}, 99);

add_action('template_redirect', function () {
    if (!isset($_GET['portal_verify'])) {
        return;
    }
    nocache_headers();
    header('Referrer-Policy: no-referrer');
    $id = absint($_GET['portal_verify']);
    $token = isset($_GET['token']) && is_string($_GET['token']) ? wp_unslash($_GET['token']) : '';
    $hash = get_user_meta($id, '_sys62_token_hash', true);
    $expires = (int) get_user_meta($id, '_sys62_token_expires', true);
    $user = get_user_by('id', $id);
    if (!$user || !sys62_pending($user) || !preg_match('/^[a-f0-9]{64}$/D', $token)
        || !$hash || $expires < time() || !hash_equals($hash, hash('sha256', $token))) {
        wp_die('Ссылка недействительна или уже использована.', 'Подтверждение почты', array('response' => 400));
    }
    // Generate the password link before changing verification state: preserve retry on failure.
    $key = get_password_reset_key($user);
    if (is_wp_error($key)) {
        wp_die('Не удалось создать ссылку для пароля. Повторите попытку.', '', array('response' => 503));
    }
    delete_user_meta($id, '_sys62_pending');
    delete_user_meta($id, '_sys62_token_hash');
    delete_user_meta($id, '_sys62_token_expires');
    update_user_meta($id, '_sys62_verified_at', time());
    wp_safe_redirect(network_site_url('wp-login.php?action=rp&key=' . rawurlencode($key)
        . '&login=' . rawurlencode($user->user_login), 'login'));
    exit;
});

add_filter('wp_mail_from', function () { return 'noreply@learn.selectads.ru'; });
add_filter('wp_mail_from_name', function () { return 'SelectAds Learn'; });
add_action('phpmailer_init', function ($mailer) {
    $mailer->Sender = 'noreply@learn.selectads.ru';
    // Optional credentials are private constants in wp-config.php, never in this plugin.
    // Connect locally and verify the public certificate name through PHP TLS context peer_name.
    if (defined('SYS62_SMTP_USER') && defined('SYS62_SMTP_PASSWORD')) {
        $mailer->isSMTP();
        $mailer->Host = '127.0.0.1';
        $mailer->SMTPOptions = array('ssl' => array(
            'verify_peer' => true,
            'verify_peer_name' => true,
            'peer_name' => 'mail.learn.selectads.ru',
            'SNI_enabled' => true,
        ));
        $mailer->Port = 587;
        $mailer->SMTPAuth = true;
        $mailer->SMTPSecure = 'tls';
        $mailer->Username = SYS62_SMTP_USER;
        $mailer->Password = SYS62_SMTP_PASSWORD;
        $mailer->Timeout = 15;
    }
});

function sys62_may_notify() {
    return current_user_can('manage_options') || current_user_can('sys62_notify');
}
add_action('init', function () {
    $role = get_role('lp_teacher');
    if ($role && !$role->has_cap('sys62_notify')) {
        $role->add_cap('sys62_notify');
    }
});
add_action('admin_menu', function () {
    if (sys62_may_notify()) {
        add_menu_page('Уведомление учащимся', 'Уведомления курса', 'read', 'sys62-notify', 'sys62_notify_page', 'dashicons-email');
    }
});
function sys62_notify_page() {
    if (!sys62_may_notify()) {
        wp_die('Недостаточно прав.', '', array('response' => 403));
    }
    echo '<div class="wrap"><h1>Уведомление учащимся</h1>';
    echo '<p>Портал отправит письмо зарегистрированным учащимся с подтверждённой почтой.</p>';
    if (isset($_GET['sent'])) {
        echo '<div class="notice notice-success"><p>Передано почтовому серверу: ' . absint($_GET['sent'])
            . '. Ошибок отправки: ' . absint(isset($_GET['failed']) ? $_GET['failed'] : 0) . '.</p></div>';
    }
    echo '<form method="post" action="' . esc_url(admin_url('admin-post.php')) . '">';
    wp_nonce_field('sys62_notify');
    echo '<input type="hidden" name="action" value="sys62_notify">';
    echo '<p><label>Тема<br><input class="large-text" name="subject" maxlength="160" required></label></p>';
    echo '<p><label>Сообщение преподавателя<br><textarea class="large-text" name="message" rows="8" required></textarea></label></p>';
    submit_button('Отправить уведомление');
    echo '</form></div>';
}
add_action('admin_post_sys62_notify', function () {
    if (!sys62_may_notify()) {
        wp_die('Недостаточно прав.', '', array('response' => 403));
    }
    check_admin_referer('sys62_notify');
    $subject = sanitize_text_field(wp_unslash(isset($_POST['subject']) ? $_POST['subject'] : ''));
    $message = sanitize_textarea_field(wp_unslash(isset($_POST['message']) ? $_POST['message'] : ''));
    if (!$subject || !$message) {
        wp_die('Укажите тему и текст.', '', array('response' => 400));
    }
    $sent = 0;
    $failed = 0;
    foreach (get_users(array('role__in' => array('subscriber', 'lp_student'))) as $learner) {
        if (sys62_pending($learner) || !get_user_meta($learner->ID, '_sys62_verified_at', true)) {
            continue;
        }
        $ok = wp_mail($learner->user_email, '[Учебный портал] ' . $subject,
            $message . "\n\nПреподаватель: " . wp_get_current_user()->display_name . "\n" . home_url('/'),
            array('Auto-Submitted: auto-generated'));
        $ok ? $sent++ : $failed++;
    }
    update_option('sys62_last_announcement', array('at' => time(), 'sent' => $sent, 'failed' => $failed), false);
    wp_safe_redirect(add_query_arg(array('page' => 'sys62-notify', 'sent' => $sent, 'failed' => $failed), admin_url('admin.php')));
    exit;
});
