<?php
/** Run with wp eval-file and a private JSON file as the first argument. */
if (!defined('WP_CLI') || !WP_CLI || empty($args[0])) {
    exit(1);
}
$config = json_decode(file_get_contents($args[0]), true, 512, JSON_THROW_ON_ERROR);
foreach (array('wordpress_admin', 'wordpress_teacher', 'mail_noreply') as $required) {
    if (empty($config[$required])) {
        WP_CLI::error('Missing private configuration.');
    }
}
wp_set_current_user(1);
wp_set_password($config['wordpress_admin'], 1);
wp_update_user(array('ID' => 1, 'display_name' => 'Администратор SelectAds Learn',
    'user_email' => 'support@learn.selectads.ru'));
update_option('blogname', 'SelectAds Learn');
update_option('blogdescription', 'Практические курсы системного администрирования');
update_option('admin_email', 'support@learn.selectads.ru');
update_option('timezone_string', 'Europe/Moscow');
update_option('users_can_register', 1);
update_option('default_role', 'subscriber');
update_option('blog_public', 0); // Temporary educational stand.

$wpconfig = ABSPATH . 'wp-config.php';
$text = file_get_contents($wpconfig);
if (strpos($text, "define('SYS62_SMTP_USER'") === false) {
    $block = "\n// Private local SMTP configuration.\n"
        . "define('SYS62_SMTP_USER', 'noreply@learn.selectads.ru');\n"
        . "define('SYS62_SMTP_PASSWORD', " . var_export($config['mail_noreply'], true) . ");\n";
    $pos = strpos($text, '/* That');
    if ($pos === false) {
        $pos = strpos($text, "require_once ABSPATH");
    }
    if ($pos === false) {
        WP_CLI::error('Could not locate a safe position in wp-config.php.');
    }
    file_put_contents($wpconfig, substr($text, 0, $pos) . $block . substr($text, $pos));
    chmod($wpconfig, 0640);
}

foreach (array('enable_register_profile' => 'no', 'enable_registration_checkout' => 'no',
    'guest_checkout' => 'no', 'enable_login_profile' => 'yes') as $key => $value) {
    LP_Settings::update_option($key, $value);
}
$teacher = get_user_by('login', 'teacher');
if (!$teacher) {
    $id = wp_insert_user(array('user_login' => 'teacher', 'user_pass' => $config['wordpress_teacher'],
        'user_email' => 'noreply@learn.selectads.ru', 'display_name' => 'Преподаватель курса', 'role' => 'lp_teacher'));
    if (is_wp_error($id)) {
        WP_CLI::error($id->get_error_message());
    }
    // A trusted staff account created by the administrator, not learner self-registration.
    delete_user_meta($id, '_sys62_pending');
    update_user_meta($id, '_sys62_verified_at', time());
    $teacher = get_user_by('id', $id);
}
$ids = get_option('sys62_content_ids', array());
function sys62_page($key, $title, $slug, $content, &$ids) {
    if (empty($ids[$key]) || !get_post($ids[$key])) {
        $ids[$key] = wp_insert_post(array('post_type' => 'page', 'post_status' => 'publish',
            'post_title' => $title, 'post_name' => $slug, 'post_content' => $content), true);
        if (is_wp_error($ids[$key])) {
            WP_CLI::error('Could not create page.');
        }
    }
    return (int) $ids[$key];
}
$home = sys62_page('home', 'Учитесь на практике', 'home',
    '<h2>Системное администрирование начинается с практики</h2><p>Короткие занятия, понятные команды и задания для самостоятельной работы.</p>'
    . '<p><a href="/courses/">Открыть каталог курсов</a> · <a href="/wp-login.php?action=register">Зарегистрироваться</a> · <a href="/profile/">Личный кабинет</a></p>'
    . '<h3>Первый курс — основы Linux</h3><p>Разберите работу файловой системы и права доступа. Бесплатный вводный курс для начинающих.</p>'
    . '<h3>Как начать обучение</h3><ol><li>Создайте учётную запись.</li><li>Подтвердите почту по ссылке и задайте пароль.</li><li>Войдите и запишитесь на курс.</li></ol>'
    . '<p>Поддержка: support@learn.selectads.ru. Пн–пт, 10:00–19:00 МСК.</p>', $ids);
$courses = sys62_page('courses', 'Каталог курсов', 'courses', '[learn_press_courses]', $ids);
$profile = sys62_page('profile', 'Личный кабинет', 'profile',
    '<p>Новый учащийся? <a href="/wp-login.php?action=register">Зарегистрируйтесь и подтвердите почту</a>.</p>[learn_press_profile]', $ids);
$checkout = sys62_page('checkout', 'Запись на курс', 'checkout', '[learn_press_checkout]', $ids);
LP_Settings::update_option('courses_page_id', $courses);
LP_Settings::update_option('profile_page_id', $profile);
LP_Settings::update_option('checkout_page_id', $checkout);
update_option('show_on_front', 'page');
update_option('page_on_front', $home);

if (empty($ids['course']) || !get_post($ids['course'])) {
    $ids['course'] = wp_insert_post(array('post_type' => 'lp_course', 'post_status' => 'publish',
        'post_author' => $teacher->ID, 'post_title' => 'Основы Linux: первые шаги', 'post_name' => 'linux-basics',
        'post_excerpt' => 'Файловая система, базовые команды и права доступа. Бесплатный вводный курс.',
        'post_content' => '<p>Научитесь ориентироваться в каталогах Linux и управлять доступом к файлам.</p><p>Курс состоит из двух коротких занятий с практическими заданиями.</p>'), true);
    if (is_wp_error($ids['course'])) {
        WP_CLI::error('Could not create course.');
    }
    foreach (array('_lp_regular_price' => 0, '_lp_price' => 0, '_lp_duration' => '4 week',
        '_lp_max_students' => 100, '_lp_retake_count' => 0, '_lp_passing_condition' => 80,
        '_lp_course_result' => 'evaluate_lesson') as $key => $value) {
        update_post_meta($ids['course'], $key, $value);
    }
    if (!function_exists('learn_press_course_insert_section')) {
        require_once WP_PLUGIN_DIR . '/learnpress/inc/admin/lp-admin-functions.php';
    }
    $section = learn_press_course_insert_section(array('section_name' => 'Базовые навыки',
        'section_course_id' => $ids['course'], 'section_order' => 1,
        'section_description' => 'От первых команд к безопасной работе с файлами.'));
    if (!$section) {
        WP_CLI::error('Could not create course curriculum.');
    }
    $lessons = array(
        array('Файловая система и навигация', '<p>Команды pwd, ls и cd помогают ориентироваться в файловой системе.</p><pre>pwd\nls -la\ncd /tmp</pre><p>Практика: создайте каталог в домашней папке и запишите его абсолютный путь.</p>'),
        array('Права доступа к файлам', '<p>В Linux права задаются для владельца, группы и остальных пользователей.</p><pre>touch practice.txt\nchmod 640 practice.txt\nls -l practice.txt</pre><p>Практика: объясните, кто может читать и изменять practice.txt после chmod 640.</p>'),
    );
    foreach ($lessons as $index => $lesson) {
        $id = wp_insert_post(array('post_type' => 'lp_lesson', 'post_status' => 'publish',
            'post_author' => $teacher->ID, 'post_title' => $lesson[0], 'post_content' => $lesson[1]), true);
        if (is_wp_error($id)) {
            WP_CLI::error('Could not create lesson.');
        }
        update_post_meta($id, '_lp_duration', '20 minute');
        update_post_meta($id, '_lp_preview', 'yes');
        learn_press_course_insert_section_item(array('section_id' => $section, 'item_id' => $id,
            'item_order' => $index + 1, 'item_type' => 'lp_lesson'));
    }
}
update_option('sys62_content_ids', $ids, false);
update_option('permalink_structure', '/%postname%/');
flush_rewrite_rules(false);
WP_CLI::success('Portal configured; course ID ' . (int) $ids['course'] . '.');
