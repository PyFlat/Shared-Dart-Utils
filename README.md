<div align="center">
  <img src="https://raw.githubusercontent.com/PyFlat/Shared-Dart-Utils/main/doc/images/icon.svg" width="72" alt="" />
  <h1>pyflat_shared_utils</h1>
  <p>The toolbox behind the Dart servers of <a href="https://github.com/PyFlat">PyFlat</a></p>
  <p>
    <a href="https://pub.dev/packages/pyflat_shared_utils"><img src="https://img.shields.io/pub/v/pyflat_shared_utils?style=flat-square&color=26527c" alt="pub package" /></a>
    <img src="https://img.shields.io/badge/license-MIT-26527c?style=flat-square" alt="MIT License" />
  </p>
</div>

<p align="center">
  <img src="https://raw.githubusercontent.com/PyFlat/Shared-Dart-Utils/main/doc/images/logger.svg" alt="Logger output with colored levels, service tags and a live timer" />
</p>

| Tool | What it does |
|---|---|
| 📝 [**Logger**](#logger) | Service tags, colors, log files and live timers for slow work |
| ⏱️ [**TaskManager**](#taskmanager) | Periodic jobs, on the main isolate or in a worker pool |
| 🚦 [**RateLimiter**](#ratelimiter) | Per-IP limits for shelf requests |
| 📦 [**JsonResponse**](#jsonresponse) | Shelf responses with a JSON body in one call |
| 🔍 [**Lint**](#lint) | Catches positional parameters that are easy to swap |

```sh
dart pub add pyflat_shared_utils
```

## Logger

```dart
part 'logger.service_logger.g.dart';

@logServices
class Services {
  static LogService app = LogService('app');
  static LogService db = LogService('database');
}

final logger = Logger(services: allServices);

logger.app.info('Server started on port 8080');
final users = await logger.db.timed('Loading users', loadUsers);
```

`dart run build_runner build` generates one getter per service. Without the builder, use
`ServiceLogger(logger, LogService('api'))`.

- **`timed`** shows a live timer while the work runs, then logs how long it took
- **Log files** go to `logs/`, old ones are cleaned up after `keepDays` (14)
- **`noPrint: true`** keeps a line out of the terminal but in the file
- **`logStream`** emits every line, for example for a dashboard
- **Styles** like `LogStyle.bold + LogStyle.blue` override the level color

## TaskManager

```dart
final tasks = TaskManager(logger: logger.app);

tasks.registerTasks([
  ScheduledTask('cleanup', const Duration(minutes: 10), cleanUpSessions),
  ScheduledTask('rebuild', const Duration(hours: 1), rebuildIndex, mode: TaskMode.isolate),
]);
```

- **`TaskMode.isolate`** runs the job in a pool of 3 worker isolates, so heavy work never blocks the server
- **`runImmediately`** runs once at registration, **`skipIfRunning`** prevents overlapping runs
- **`onSuccess`** gets the result, **`onError`** returns `true` to mark an error as handled
- **`ScheduledTask.withContext`** hands each run a fresh context, like an access token, from a `contextProvider`
- **`runTaskImmediately`** for one-off jobs, **`dispose()`** to stop everything

## RateLimiter

```dart
final limiter = RateLimiter(
  minInterval: const Duration(seconds: 1),
  maxPerWindow: 10,
  window: const Duration(minutes: 15),
);

if (!limiter.allow(request)) return JsonResponse.tooManyRequests({'error': 'Slow down'});
```

The client IP comes from `CF-Connecting-IP`, `X-Forwarded-For` or the connection. Those headers can be forged, so only
trust them behind a proxy that sets them, or pass your own `getIpFromRequest`.

## JsonResponse

```dart
return JsonResponse.ok({'id': user.id});
return JsonResponse.notFound({'error': 'User not found'});
```

Also `badRequest`, `unauthorized`, `forbidden`, `conflict`, `tooManyRequests`, `internalServerError` and
`serviceUnavailable`.

## Lint

`avoid_ambiguous_positional_parameters` warns about functions like `void resize(int width, int height)`, where
swapped arguments compile without complaint, and offers a quick fix to named parameters. Turn it on in
`analysis_options.yaml`:

```yaml
plugins:
  pyflat_shared_utils:
    version: ^0.0.14
    diagnostics:
      avoid_ambiguous_positional_parameters: true
```

---

Examples in [example/](example/) · [Changelog](CHANGELOG.md) · [MIT License](LICENSE)
