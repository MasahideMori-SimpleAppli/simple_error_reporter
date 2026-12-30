---
name: simple-error-reporter-error-reporting
description: Report errors from a Flutter app to your own backend with the simple_error_reporter package. Use when setting up automatic error reporting, reporting caught exceptions manually, adding user consent, authentication, or retries to error reports, or implementing the endpoint that receives them.
---

# Error reporting with simple_error_reporter

`ErrorReporter` is a singleton for web and native. After `init`, it reports
uncaught errors from `FlutterError.onError` and
`PlatformDispatcher.instance.onError`.

## Setup

Call `init` once, after `WidgetsFlutterBinding.ensureInitialized()` and before
`runApp`.

```dart
import 'package:flutter/material.dart';
import 'package:simple_error_reporter/simple_error_reporter.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // If user consent is required, start with false and set it to true
  // once the user agrees. It is true by default.
  ErrorReporter().allowReporting = false;
  ErrorReporter().init(
    endpointUrl: 'https://api.example.com/errors',
    appName: 'my_app',
    appVersion: '1.0.0',
    extraInfo: {'platform': 'web'},
    onSendFailure: (reportData) async {
      // Optional: save reportData to send it later.
    },
  );
  runApp(const MaterialApp(home: Placeholder()));
}
```

Calling `init` twice fails an assertion in debug builds. Pass existing handlers
as `flutterErrorOnError` and `platformDispatcherOnError`.

## Report a caught error

Caught errors are not reported automatically.

```dart
import 'package:simple_error_reporter/simple_error_reporter.dart';

Future<void> runReported(Future<void> Function() action) async {
  try {
    await action();
  } catch (e, st) {
    await ErrorReporter().reportError(
      e,
      st,
      customExtraInfo: {'location': 'HomeScreen'},
    );
  }
}
```

`reportError` never throws. Do not put passwords, tokens, or personal data in
the extra info. Its values must be JSON-encodable.

## Options must be passed again to reportError

The `getJWT`, timeout, `resType`, `charset`, and timing options of `init` apply
only to automatically caught errors. Pass them to each `reportError` call too.
With `ErrorReporterForNative`, this includes `securityContext` and
`badCertificateCallback`.

`getJWT` must return a non-null `String`. If it throws, the report is dropped
and `onSendFailure` is not called.

## When a report is not sent

| Reason | Default | How to change |
|---|---|---|
| Too many reports | 3 per 60 seconds | `maxReportsPerWindow` and `rateLimitWindow` of `init` |
| Same error, stack trace, and `customExtraInfo` as one already sent | Not sent | `avoidDuplicate` of `init` |
| `allowReporting` is false | true (reports are sent) | `ErrorReporter().allowReporting` |

`onSendFailure` is not called in these cases, only when sending failed. When
testing, change the error message each time and keep the rate limit in mind.

## Retry

Reports are sent once by default. To retry, set both values before `init`.
`EnumServerResponseStatus` requires `simple_https_service` as a direct
dependency.

```dart
import 'package:simple_error_reporter/simple_error_reporter.dart';
import 'package:simple_https_service/simple_https_service.dart';

void configureErrorReporterRetry() {
  ErrorReporterConfig()
    ..maxRetries = 3
    ..retryCondition = (url, res, error) =>
        res.resultStatus == EnumServerResponseStatus.serverError ||
        res.resultStatus == EnumServerResponseStatus.timeout;
}
```

## Backend endpoint

It receives an HTTPS POST with this JSON:

```json
{
  "app_name": "my_app",
  "app_version": "1.0.0",
  "error_msg": "Exception: something went wrong",
  "stacktrace": "#0 ...",
  "timestamp": "2026-05-27T03:00:00.000Z",
  "extra_info": {"platform": "web"},
  "custom_extra_info": {"location": "HomeScreen"}
}
```

- `stacktrace`, `extra_info`, and `custom_extra_info` may be null.
- `timestamp` is the device's UTC time. Record the server time as well.
- Respond with 2xx and a JSON object such as `{}`. With an empty or non-object
  body, the report counts as failed, `onSendFailure` is called, and the same
  error can be sent again. If the server cannot return JSON, set
  `resType: EnumServerResponseType.text`.

## Self-signed certificates

Use `ErrorReporterForNative` (not available on web) instead of `ErrorReporter`,
with `securityContext`. Do not initialize both, or errors are reported twice.
See the `simple-https-service-self-signed-certificates` skill of
`simple_https_service`.
