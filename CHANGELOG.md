## 0.0.16

- Added `ScheduledTask.quiet` for frequent tasks: runs and skipped runs are not logged at all, not even to the file; errors still are

## 0.0.15

- `RateLimiter` only trusts `CF-Connecting-IP` and `X-Forwarded-For` from proxies in loopback and private networks,
  otherwise the address of the connection counts. `X-Forwarded-For` is read from the right, skipping trusted proxies.
  Pass `RateLimitKeys.ip(trustedProxies: RateLimitKeys.anyNetwork)` for the old behavior
- Added `keyFromRequest` to `RateLimiter` with `RateLimitKeys.ip` and `RateLimitKeys.context`; `getIpFromRequest` is
  deprecated

## 0.0.14

- Added `mode` and `runImmediately` to `ScheduledTask` and `TaskManager.registerTasks` to register a list of tasks; the `registerTask` parameters still override them
- `TaskMode` now lives next to `ScheduledTask` (still exported from the package)

## 0.0.13

- Added `onError` to `TaskManager`: return `true` to mark an error as handled so it is not logged (runs inside the worker for isolate tasks)
- Added `ScheduledTask.skipIfRunning` to skip a run while the previous one is still active; isolate tasks always skip
- Fixed a failing `contextProvider` in isolate mode causing an unhandled async error

## 0.0.12

- Fixed `[CRITICAL]` log lines having no space between level and service

## 0.0.11

- Upgraded to `build` 5 (dependents now need a `build` 5 compatible toolchain)
- Upgraded dev dependencies `analyzer_testing` and `test_reflective_loader`

## 0.0.10

- Added `RateLimiter`

## 0.0.9

- Fixed `TaskManager` isolate-mode tasks corrupting `Logger` output

## 0.0.8

- Added Task-Manager

## 0.0.7

- Renamed `force_named_parameters` to `avoid_ambiguous_positional_parameters` to refine the rule's scope and eliminate unwanted warnings

## 0.0.6

- No-Print now also works for timed logs
- Styles no get applied for timed logs
- Running timed logs from within an isolate should work now

## 0.0.5

- Added tooManyRequests response to JsonResponse

## 0.0.4

- Added isolate forward port to make it possible to log from within an isolate

## 0.0.3

- Fixed timed logs to not break when logging afterwards

## 0.0.2

- Added support for timed logs

## 0.0.1-dev.2

- Bug fix

## 0.0.1-dev.1

- Initial version.
