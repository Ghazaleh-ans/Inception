#!/bin/sh
set -e

DB_PASSWORD=$(cat /run/secrets/db_password)
WP_ADMIN_PASSWORD=$(cat /run/secrets/wp_admin_password)
WP_USER_PASSWORD=$(cat /run/secrets/wp_user_password)

# First start only: the volume has no wp-config.php yet.
if [ ! -f wp-config.php ]; then
    wp core download --allow-root
    wp config create --allow-root \
        --dbname="$MYSQL_DATABASE" --dbuser="$MYSQL_USER" \
        --dbpass="$DB_PASSWORD" --dbhost=mariadb:3306
    wp core install --allow-root \
        --url="https://$DOMAIN_NAME" --title="$WP_TITLE" \
        --admin_user="$WP_ADMIN_USER" --admin_password="$WP_ADMIN_PASSWORD" \
        --admin_email="$WP_ADMIN_EMAIL" --skip-email
    wp user create --allow-root "$WP_USER" "$WP_USER_EMAIL" \
        --role=author --user_pass="$WP_USER_PASSWORD"
    wp theme install pixl --activate --allow-root

    # Replace the default published content (Hello world post, Sample Page).
    # The Privacy Policy page is a draft, so it is kept.
    wp post delete --force --allow-root \
        $(wp post list --post_type=post,page --post_status=publish --format=ids --allow-root)
    wp post create --allow-root --user="$WP_ADMIN_USER" --post_status=publish \
        --post_title="Inception" --post_content='<p>Inception is a system administration project from the 42 curriculum: a small web infrastructure built with Docker inside a virtual machine.</p>
<p>Three containers, each built from its own Dockerfile on Debian, are started with docker compose:</p>
<ul>
<li><strong>NGINX</strong>: the only entry point, HTTPS on port 443 with TLS 1.2 or 1.3.</li>
<li><strong>WordPress + php-fpm</strong>: runs this site.</li>
<li><strong>MariaDB</strong>: stores the WordPress database.</li>
</ul>
<p>The containers talk over a private Docker network, keep their data in two Docker volumes on the host, and read their passwords from Docker secrets, so no credential is stored in the repository.</p>'
    wp post create --allow-root --user="$WP_ADMIN_USER" --post_status=publish \
        --post_type=page --post_title="About me" \
        --post_content="<p>I'm Ghazaleh Ansari. I'm a mechanical engineer who became a software engineer!</p>"
    chown -R www-data:www-data /var/www/html
fi

exec php-fpm8.2 --nodaemonize --force-stderr
