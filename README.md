# udm-torrent-bridge

Torrent bridge for [Universal Download Manager (UDM)](https://github.com/AliYar-Khan/udm).

A headless Flutter desktop app that wraps `libtorrent_flutter` (libtorrent 2.0) and exposes a REST API + WebSocket over localhost. UDM spawns this as a subprocess to add BitTorrent support without GPL license contamination.

## License

**GPL v3** — see [LICENSE](LICENSE).

## API

| Method | Path | Description |
|--------|------|-------------|
| `GET` | `/health` | Server health + torrent count |
| `POST` | `/torrents` | Add magnet/URL torrent |
| `POST` | `/torrents/file` | Add .torrent file (multipart) |
| `GET` | `/torrents` | List all torrents |
| `GET` | `/torrents/:id` | Single torrent status |
| `POST` | `/torrents/:id/pause` | Pause torrent |
| `POST` | `/torrents/:id/resume` | Resume torrent |
| `POST` | `/torrents/:id/remove` | Remove torrent |
| `PUT` | `/settings` | Update speed limits |
| `POST` | `/shutdown` | Graceful shutdown |
| `WS` | `/ws` | Real-time progress events |

## Build

```bash
flutter build linux   # or macos, windows
```

The binary is output to `build/linux/x64/release/bundle/`.
