*This project has been created as part of the 42 curriculum by gansari.*

# Inception

![alt text](https://media3.giphy.com/media/v1.Y2lkPTc5MGI3NjExcnd4eHR5aWptbDIxNjZoa2toZ3ltam14aGc0M3Zlbnk2cjNuajQyayZlcD12MV9pbnRlcm5hbF9naWZfYnlfaWQmY3Q9Zw/bUkXxGkGYb5bq/giphy.gif)

## Description

Inception is a system administration project. The goal is to build a small web infrastructure
with Docker, inside a virtual machine.

The stack runs a WordPress website on three containers:

- **nginx**: the web server and the only way into the stack. It accepts HTTPS on port 443 only
  (TLS 1.2 and 1.3).
- **wordpress**: WordPress with php-fpm. It runs the PHP code.
- **mariadb**: the database that stores the site's posts, users and settings.

I wrote each image myself from a plain Debian image. `docker compose` connects the containers
and a `Makefile` starts everything. With this project I learned how images, containers, volumes,
networks and secrets work, and how to set up TLS on NGINX.

## Instructions

### Prerequisites

- A Linux virtual machine (I use Debian).
- Docker Engine with the Compose plugin, `make` and `git`.
- Your user is in the `docker` group, so you can use `docker` without `sudo`.
- This line in `/etc/hosts`, so the domain points to your own machine:
  ```
  127.0.0.1   gansari.42.fr
  ```

### Configuration

The repository has no passwords in it. Before the first start, create these files yourself.
Git ignores both `srcs/.env` and `secrets/`.

**`srcs/.env`**: settings that are not secret.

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

The admin username must not contain "admin" or "administrator".

**`secrets/`**: one password per file. Put only the value in each file, nothing else.

| File                            | Used for                              |
|---------------------------------|---------------------------------------|
| `secrets/db_password.txt`       | the WordPress database user           |
| `secrets/db_root_password.txt`  | the MariaDB root user                 |
| `secrets/wp_admin_password.txt` | the WordPress administrator           |
| `secrets/wp_user_password.txt`  | the second WordPress user             |

### Run

| Command       | What it does                                                         |
|---------------|----------------------------------------------------------------------|
| `make`        | creates the data folders, builds the images and starts the stack     |
| `make down`   | stops and removes the containers (the data stays)                    |
| `make clean`  | like `make down`, and also removes the images                        |
| `make fclean` | removes containers, images, volumes **and all data** (asks for sudo) |
| `make re`     | `make fclean`, then `make`                                           |

Then open **https://gansari.42.fr**. The browser shows a warning because the certificate is
self-signed. Accept it to continue. The admin panel is at **https://gansari.42.fr/wp-admin**.

More details are in [USER_DOC.md](USER_DOC.md) (for users) and [DEV_DOC.md](DEV_DOC.md)
(for developers).

## Project description

### Use of Docker and sources

```
Makefile
srcs/
  docker-compose.yml          # the 3 services, 2 volumes, 1 network, 4 secrets
  .env                        # settings (not in git)
  requirements/
    mariadb/                  # Dockerfile, conf/50-server.cnf, tools/entrypoint.sh
    wordpress/                # Dockerfile, conf/www.conf, tools/entrypoint.sh
    nginx/                    # Dockerfile, conf/inception.conf
secrets/                      # passwords (not in git)
```

Each service (except NGINX) has its own folder with a `Dockerfile` and a `conf/` folder for its config file.
MariaDB and WordPress also have a `tools/` folder for their start script. NGINX needs no script:
it starts `nginx` directly.

A request goes through the stack like this:

```
browser --HTTPS 443--> nginx --FastCGI 9000--> wordpress (php-fpm) --SQL 3306--> mariadb
```

NGINX sends static files (images, CSS, JS) itself. It sends PHP files to php-fpm in the
wordpress container. NGINX and WordPress share the same site files volume. WordPress reads and
writes its data in MariaDB.

### Main design choices

- **Base image `debian:bookworm`.** The subject asks for the penultimate stable version. Debian 13
  (trixie) is the current stable, so bookworm (Debian 12) is the one before it.
- **Image tags `<service>:inception`.** The image name is the service name. I added a tag so
  Docker does not use the forbidden `latest` tag by default.
- **Start scripts end with `exec`.** The script does the first-time setup, then `exec` replaces
  the shell with the real server. The server becomes PID 1, receives stop signals and needs no
  `sleep infinity` or `tail -f` tricks.
- **Setup runs only once.** MariaDB creates the database only if it does not exist yet. WordPress
  installs only if `wp-config.php` is missing. A restart keeps the data and skips setup.
- **wp-cli** installs and configures WordPress from the start script, so no clicks in the browser
  are needed. It also creates the two users: the administrator and an author.
- **php-fpm listens on port 9000** so NGINX can reach it over the Docker network.
- **Healthcheck + `depends_on`.** MariaDB has a healthcheck (`mariadb-admin ping`). WordPress
  starts only when MariaDB is healthy, so the install never runs against a database that is
  not ready.
- **Self-signed certificate.** It is made with `openssl` when the nginx image is built. A public
  certificate authority only signs for domains you own, and `gansari.42.fr` exists only in my
  `/etc/hosts`.
- **Passwords in Docker secrets, settings in `.env`.** See the comparison below.
- **Volume data in `$HOME/data`.** In the VM my user is `gansari`, so the data is in
  `/home/gansari/data`, as the subject asks.
- **`restart: unless-stopped`.** A container that crashes starts again by itself.

### Virtual Machines vs Docker

A virtual machine emulates a whole computer. It has its own operating system and its own kernel.
This gives strong isolation, but a VM is heavy: it uses gigabytes and takes minutes to boot.
A container shares the kernel of the host. Linux only separates its processes, files and network
(with namespaces and cgroups). This makes containers small and fast: they start in seconds.
In this project I use both: the VM is the "server", and the containers inside it are the services.

### Secrets vs Environment Variables

Environment variables are easy to use, but they are not a safe place for passwords. Anyone who
can run `docker inspect` sees them, every process in the container can read them, and they can
end up in logs. Docker secrets are files mounted at `/run/secrets/<name>`, only in the containers
that ask for them. `docker inspect` does not show their content. So I keep normal settings
(domain, usernames, database name) in `.env` and the passwords in `secrets/`. Git ignores both.

### Docker Network vs Host Network

With `network: host`, a container uses the network of the host directly. There is no isolation:
each port the container opens is open on the host too. A user-defined bridge network is private.
The containers on it find each other by name (`mariadb`, `wordpress`) through Docker's built-in
DNS, and only the ports I publish can be reached from outside. This project uses one bridge network
called `inception`, and only NGINX publishes a port (443). MariaDB and php-fpm cannot be reached
from outside.

### Docker Volumes vs Bind Mounts

A bind mount puts any folder of the host into a container. It depends on how the host's folders
are set up, and Docker does not manage it. A named volume is created and managed by Docker. It has
a name and you can list, inspect and remove it with `docker volume` commands. The subject requires
named volumes. I use two of them (`mariadb` and `wordpress`) with `driver_opts`, so Docker stores
their data in `/home/gansari/data`. They are still named volumes that Docker manages.

## Resources

- Complete Intro to Containers, v2 (course): https://master.dev/courses/complete-intro-containers-v2/
- Docker documentation: https://docs.docker.com/
- Compose file reference: https://docs.docker.com/reference/compose-file/
- Dockerfile best practices: https://docs.docker.com/build/building/best-practices/
- Install Docker Engine on Debian: https://docs.docker.com/engine/install/debian/
- NGINX documentation: https://nginx.org/en/docs/
- MariaDB documentation: https://mariadb.com/kb/
- WP-CLI commands: https://developer.wordpress.org/cli/commands/
- PHP-FPM configuration: https://www.php.net/manual/en/install.fpm.configuration.php

### Use of AI

I used AI (Claude, by Anthropic) for these tasks:

- **Learning the concepts:** Docker, containers, images and volumes, how containers talk to each
  other on a Docker network, and how a container is different from a virtual machine.
- **Finding references** for the Dockerfiles, the configuration files and the start scripts.
- **Reviewing my code** for errors and syntax mistakes.
- **Drafting and polishing** this documentation.
