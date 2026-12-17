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

The container supports running as a non-root user with a read-only root filesystem and all Linux capabilities dropped—without overriding the entrypoint.

Mount a writable volume at `/minidlna` (or a custom `DATA_DIR`) for the database cache, logs, PID file, and generated configuration. When running as non-root, ensure the mounted volume ownership matches the chosen UID/GID (`chown` is skipped when not running as root):

```sh
docker run -d \
  --net=host \
  --read-only \
  --user 1000:1000 \
  --cap-drop=ALL \
  --security-opt=no-new-privileges:true \
  -v <writable data dir on host>:/minidlna \
  -v <media dir on host>:/media:ro \
  -e MINIDLNA_MEDIA_DIR=/media \
  -e MINIDLNA_FRIENDLY_NAME=MyMini \
  vladgh/minidlna
```

You can also mount a static read-only `minidlna.conf` at `/etc/minidlna.conf` (or another path specified via `CONFIG_FILE`). When the config file is read-only, `MINIDLNA_*` environment variable generation is skipped automatically:

```sh
docker run -d \
  --net=host \
  --read-only \
  --user 1000:1000 \
  --cap-drop=ALL \
  --security-opt=no-new-privileges:true \
  -v <writable data dir on host>:/minidlna \
  -v <path to minidlna.conf>:/etc/minidlna.conf:ro \
  -v <media dir on host>:/media:ro \
  vladgh/minidlna
```

In Kubernetes, use the default entrypoint with `hostNetwork: true`, a writable volume at `/minidlna` (with `fsGroup` matching `runAsGroup`), and either `MINIDLNA_*` environment variables or a read-only `ConfigMap` mounted at `/etc/minidlna.conf`:

```yaml
securityContext:
  runAsNonRoot: true
  runAsUser: 1000
  runAsGroup: 1000
  allowPrivilegeEscalation: false
  readOnlyRootFilesystem: true
  capabilities:
    drop:
      - ALL
  seccompProfile:
    type: RuntimeDefault
```

Optional runtime path overrides (none of these are written to `minidlna.conf`):

- `DATA_DIR`: Writable directory for cache, logs, PID file, and fallback config (default: `/minidlna`)
- `CONFIG_FILE`: Explicit config file path (defaults to `/etc/minidlna.conf` if present or `/etc` is writable, otherwise `${DATA_DIR}/minidlna.conf`)
- `PIDFILE`: PID file path (default: `${DATA_DIR}/minidlna.pid`)
