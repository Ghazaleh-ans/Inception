# User documentation

This page explains how to use the Inception stack. You don't need to know Docker to follow it.
Run all commands from the root folder of the project.

## What this stack provides

A WordPress website at **https://gansari.42.fr**. It runs on three services:

| Service     | What it does                                                                        |
|-------------|-------------------------------------------------------------------------------------|
| `nginx`     | The web server. It is the only way in, and it only accepts HTTPS on port 443.      |
| `wordpress` | WordPress with php-fpm. It builds the pages.                                       |
| `mariadb`   | The database. It stores posts, pages, users and settings.                          |

## Start and stop

| Command       | What it does                                                                            |
|---------------|-----------------------------------------------------------------------------------------|
| `make`        | Starts everything. The first time it also builds the images and installs WordPress.    |
| `make down`   | Stops the site. Your posts, users and files are kept.                                  |
| `make fclean` | Deletes **everything**, including all site data. It asks for your sudo password.       |

After `make down`, run `make` again to get the site back with the same data.
The first start takes a minute or two. Later starts are fast.

If a service crashes, Docker starts it again by itself.

## Access the website and the admin panel

- **Website:** https://gansari.42.fr
- **Admin panel:** https://gansari.42.fr/wp-admin

The browser shows a security warning the first time. This is normal: the certificate is
self-signed, which means we made it ourselves and no public authority signed it. Click
"Advanced", then "Accept the risk" (or "Proceed"), to open the site.

`http://` (port 80) does not work. Always use `https://`.

## Credentials

There are two WordPress users:

- the **administrator**, who can change everything,
- a second user with the **author** role, who can write posts.

| What                          | Where                                         |
|-------------------------------|-----------------------------------------------|
| Usernames and emails          | `srcs/.env` (`WP_ADMIN_USER`, `WP_USER`, ...) |
| WordPress administrator password | `secrets/wp_admin_password.txt`            |
| WordPress author password     | `secrets/wp_user_password.txt`                |
| Database user password        | `secrets/db_password.txt`                     |
| Database root password        | `secrets/db_root_password.txt`                |

**Change a WordPress password:** log in to the admin panel, go to **Users → Profile**, and set a new
password. This changes it only in the database. Update the secret file too, so it stays the same.

**Change a value in the files:** the files are used only when the site is installed for the first
time. To use new values, edit the files and install again with `make fclean` then `make`.
This **deletes all site data**.

These files are not in git, and they must never be committed. Don't share them.

## Check that everything works

1. See the containers:
   ```
   docker ps
   ```
   You should see `nginx`, `wordpress` and `mariadb`, all with the status `Up`.
   `mariadb` should also say `(healthy)`.

2. Read the logs of one service if something looks wrong:
   ```
   docker logs nginx
   docker logs wordpress
   docker logs mariadb
   ```

3. Open https://gansari.42.fr in the browser. You should see the WordPress site.

4. Log in at https://gansari.42.fr/wp-admin with the administrator, and once with the author.

5. Check the site from the terminal:
   ```
   curl -k -I https://gansari.42.fr
   ```
   The first line should be `HTTP/1.1 200 OK`.
