# MiniDLNA ([Dockerfile](Dockerfile))

This is MiniDLNA on top of minimal Alpine.
It can be configured with environment variables.

## Usage

Prefix any configuration directive of MiniDLNA with `MINIDLNA_`
and run your container:

```sh
docker run -d \
  --net=host \
  -v <media dir on host>:/media \
  -e MINIDLNA_MEDIA_DIR=/media \
  -e MINIDLNA_FRIENDLY_NAME=MyMini \
  vladgh/minidlna
```

Note: You need to run the container in host mode for it to be able to receive UPnP broadcast packets. The default bridge mode will not work.

Specify the user ID (UID) and group ID (GID):

```sh
docker run -d \
  --net=host \
  -v <media dir on host>:/media \
  -e PUID=1000 \
  -e PGID=1000 \
  -e MINIDLNA_MEDIA_DIR=/media \
  -e MINIDLNA_FRIENDLY_NAME=MyMini \
  vladgh/minidlna
```

Specify the timezone (defaults to UTC; <https://en.wikipedia.org/wiki/List_of_tz_database_time_zones>):

```sh
docker run -d \
  --net=host \
  -v <media dir on host>:/media \
  -e TZ=US/Central \
  -e MINIDLNA_MEDIA_DIR=/media \
  -e MINIDLNA_FRIENDLY_NAME=MyMini \
  vladgh/minidlna
```

### Multiple Media dirs

Any environment variable starting with `MINIDLNA_MEDIA_DIR` will be treated as
an additional `media_dir` directive and any suffix in the variable name will
be trimmed (ex: `MINIDLNA_MEDIA_DIR_1`). This way you can declare multiple
`media_dir` directives

```sh
docker run -d \
  --net=host \
  -v <media dir on host>:/media/audio \
  -v <media dir on host>:/media/video \
  -e MINIDLNA_MEDIA_DIR_1=A,/media/audio \
  -e MINIDLNA_MEDIA_DIR_2=V,/media/video \
  -e MINIDLNA_FRIENDLY_NAME=MyMini \
  vladgh/minidlna
```

### Root Container

By default, MiniDLNA uses the standard container as the root of the tree exposed to clients.
You can use the `MINIDLNA_ROOT_CONTAINER` environment variable to specify a different container as the root:

- `.` to use the standard container (this is the default)
- `B` to use the "Browse Directory" container
- `M` to use the "Music" container
- `V` to use the "Video" container
- `P` to use the "Pictures" container

If you specify `B` and the client device is audio only, then "Music/Folders" will be used as root container and you won't see Videos.

```sh
docker run -d \
  --net=host \
  -v <media dir on host>:/media \
  -e MINIDLNA_MEDIA_DIR=/media \
  -e MINIDLNA_FRIENDLY_NAME=MyMini \
  -e MINIDLNA_ROOT_CONTAINER=M \
  vladgh/minidlna
```

See: <http://manpages.ubuntu.com/manpages/raring/man5/minidlna.conf.5.html>

### Notify interval

By default, `minidlna` will announce itself to the network every 895 seconds (roughly 15 minutes).
For some scenarios, like using a smart TV that only gets switched on on when you want to watch something, you might need to wait up to that amount of time for the service to show up.
You can use the `MINIDLNA_NOTIFY_INTERVAL` environment variable to change the notify interval to the desired number of seconds like so:

```sh
docker run -d \
  --net=host \
  -v <media dir on host>:/media \
  -e MINIDLNA_MEDIA_DIR=/media \
  -e MINIDLNA_FRIENDLY_NAME=MyMini \
  -e MINIDLNA_NOTIFY_INTERVAL=30 \
  vladgh/minidlna
```

### Running unprivileged and read-only

Mount a writable volume at `/minidlna` owned by the chosen UID/GID (and optionally a read-only config at `/etc/minidlna.conf` or `CONFIG_FILE`):

```sh
docker run -d \
  --net=host \
  --read-only \
  --user 1000:1000 \
  --cap-drop=ALL \
  -v <data dir on host>:/minidlna \
  -v <media dir on host>:/media:ro \
  -e MINIDLNA_MEDIA_DIR=/media \
  -e MINIDLNA_FRIENDLY_NAME=MyMini \
  vladgh/minidlna
```

When running as non-root or with a read-only root filesystem, `chown` and `/etc` modifications are skipped and configuration is written to `/minidlna/minidlna.conf` unless a read-only `/etc/minidlna.conf` (or `CONFIG_FILE`) is mounted.
