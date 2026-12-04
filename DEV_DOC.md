# Developer documentation

This page explains how to set up, build and manage the project as a developer.
Run all commands from the root folder of the project.

## Set up from scratch

### Prerequisites

- A Linux virtual machine. I use Debian, with a user named `gansari`, so the home folder is
  `/home/gansari`.
- Docker Engine and the Docker Compose plugin
  (see https://docs.docker.com/engine/install/debian/).
- `make` and `git`.
- Your user in the `docker` group, so you don't need `sudo` for Docker:
  ```
  sudo usermod -aG docker $USER
  ```
  Log out and log in again after this.

> Never run `sudo make`. With `sudo`, `$HOME` can become `/root`, and the data would go to
> `/root/data` instead of `/home/gansari/data`.

### Domain

Add this line to `/etc/hosts`, so the domain points to your own machine:

```
127.0.0.1   gansari.42.fr
```

### Get the code

```
git clone <repository-url> inception
cd inception
```

### Configuration files

Git ignores `srcs/.env` and `secrets/`. You have to create them by hand.

**`srcs/.env`** (example values, change them as you like):

```
DOMAIN_NAME=gansari.42.fr

# MariaDB
MYSQL_DATABASE=wordpress
MYSQL_USER=wpuser

# WordPress
WP_TITLE=Inception
WP_ADMIN_USER=boss
WP_ADMIN_EMAIL=boss@example.com
WP_USER=writer
WP_USER_EMAIL=writer@example.com
```

| Variable         | Used by              | Meaning                                         |
|------------------|----------------------|-------------------------------------------------|
| `DOMAIN_NAME`    | nginx, wordpress     | the site's domain (certificate, site URL)      |
| `MYSQL_DATABASE` | mariadb, wordpress   | the name of the WordPress database             |
| `MYSQL_USER`     | mariadb, wordpress   | the database user WordPress logs in with       |
| `WP_TITLE`       | wordpress            | the site title                                  |
| `WP_ADMIN_USER`  | wordpress            | the administrator (must not contain "admin")   |
| `WP_ADMIN_EMAIL` | wordpress            | the administrator's email                       |
| `WP_USER`        | wordpress            | the second user (role: author)                  |
| `WP_USER_EMAIL`  | wordpress            | the second user's email                         |

**`secrets/`**: one password per file, only the value:

```
mkdir -p secrets
printf '%s' 'choose-a-password' > secrets/db_password.txt
printf '%s' 'choose-a-password' > secrets/db_root_password.txt
printf '%s' 'choose-a-password' > secrets/wp_admin_password.txt
printf '%s' 'choose-a-password' > secrets/wp_user_password.txt
```

Use a different password in each file. Compose mounts each file in the containers that need it,
at `/run/secrets/<name>`. The start scripts read it with `cat`.

Before you push, check that no secret is tracked:

```
git status
git ls-files | grep -E '\.env|secrets'    # must print nothing
```

## Build and launch

`make` (same as `make up`) does two things:

1. `mkdir -p ~/data/mariadb ~/data/wordpress`: creates the folders where the volumes keep
   their data. Docker does not create them by itself.
2. `docker compose -f srcs/docker-compose.yml up -d --build`: builds the three images and starts
   the containers in the background.

All the Makefile targets:

| Target   | Command                                                    | Data kept? |
|----------|------------------------------------------------------------|------------|
| `all`    | same as `up`                                               | yes        |
| `up`     | create data folders, then `compose up -d --build`          | yes        |
| `down`   | `compose down`: stop and remove the containers             | yes        |
| `clean`  | `compose down --rmi all`: also remove the images           | yes        |
| `fclean` | `compose down --volumes --rmi all`, then `sudo rm -rf` the data folders | **no** |
| `re`     | `fclean`, then `all`                                       | **no**     |

`fclean` needs `sudo` because the files in `~/data` belong to the users inside the containers
(`mysql`, `www-data`), not to you.

Start order: `mariadb` starts first. `wordpress` waits until the MariaDB healthcheck says
"healthy". `nginx` starts after `wordpress`.

To check the compose file after a change:

```
docker compose -f srcs/docker-compose.yml config
```

## Manage containers and volumes

| Task                                 | Command                                                         |
|--------------------------------------|-----------------------------------------------------------------|
| List running containers              | `docker ps`                                                     |
| Status of the stack                  | `docker compose -f srcs/docker-compose.yml ps`                  |
| Follow the logs of a service         | `docker logs -f wordpress`                                      |
| Open a shell inside a container      | `docker exec -it mariadb sh`                                    |
| Rebuild and restart one service      | `docker compose -f srcs/docker-compose.yml up -d --build nginx` |
| List the volumes                     | `docker volume ls`                                              |
| Show where a volume stores its data  | `docker volume inspect inception_wordpress`                     |
| Show the network and its containers  | `docker network inspect inception_inception`                    |
| List the images                      | `docker images`                                                 |

Compose adds the project name `inception` in front of the volume and network names. This is
why the volumes are `inception_mariadb` and `inception_wordpress`, and the network is
`inception_inception`.

Some useful checks:

```
# The database and its users (asks for the root password)
docker exec -it mariadb mariadb -u root -p

# The WordPress users
docker exec wordpress wp user list --allow-root

# TLS: 1.2 and 1.3 work, older versions must fail
openssl s_client -connect gansari.42.fr:443 -tls1_2 < /dev/null
openssl s_client -connect gansari.42.fr:443 -tls1_1 < /dev/null
```

## Where the data is and how it persists

There are two named volumes:

| Volume                | Mounted in                                       | Data on the host               |
|-----------------------|--------------------------------------------------|--------------------------------|
| `inception_mariadb`   | `mariadb:/var/lib/mysql`                          | `/home/gansari/data/mariadb`   |
| `inception_wordpress` | `wordpress:/var/www/html` and `nginx:/var/www/html` | `/home/gansari/data/wordpress` |

They are named volumes with the `local` driver. The `driver_opts` (`type: none`, `o: bind`,
`device: ${HOME}/data/...`) tell Docker to keep the data in these folders.

The data stays when:

- you run `make down` and `make` again,
- a container crashes and restarts,
- the VM reboots.

Only `make fclean` (or `make re`) deletes it.

The start scripts check the volumes before they do any setup:

- **mariadb** creates the system tables only if `/var/lib/mysql/mysql` is missing. It creates the
  database, the user and the root password only if the database folder is missing.
- **wordpress** downloads and installs WordPress and creates the two users only if
  `wp-config.php` is missing.

So on a restart the scripts skip the setup and start the server right away with the old data.
This also means that changing `.env` or `secrets/` later has no effect on an existing install.
Run `make re` to install again with the new values.
