<?php

if (!isset($config)) {
    $config = [];
}

/*
 * COPS settings for the Yundera store listing. Every key is documented in
 * config/default.php upstream:
 * https://github.com/mikespub-org/seblucas-cops/blob/main/config/default.php
 * This file is written once, at install; your own edits here are kept.
 * Restart the app after editing it.
 */

// The Calibre library (the folder holding metadata.db), mounted at /books.
$config['calibre_directory'] = '/books/';

$config['cops_title_default'] = "COPS";

// Let nginx send book files (LinuxServer image defaults).
$config['cops_x_accel_redirect'] = "X-Accel-Redirect";
$config['cops_x_accel_mapping'] = [
    '/books/' => '/_redirect_/',
];

$config['cops_thumbnail_handling'] = "";
$config['cops_thumbnail_cache_directory'] = "/config/cache/";

/*
 * Login: HTTP basic authentication on every page and on the OPDS feed, so
 * e-reader apps sign in with the same user and password. The password is
 * generated for this install (COPS_ADMIN_PASSWORD in the app's .env) and
 * reaches PHP through the container environment. If it is ever missing,
 * fall back to a random one, so COPS never runs without a login.
 */
$copsPassword = getenv('COPS_ADMIN_PASSWORD');
if ($copsPassword === false || $copsPassword === '') {
    $copsPassword = bin2hex(random_bytes(32));
}
$config['cops_basic_authentication'] = [
    "username" => "admin",
    "password" => $copsPassword,
];
unset($copsPassword);
