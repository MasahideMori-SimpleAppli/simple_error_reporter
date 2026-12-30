import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:simple_error_reporter/simple_error_reporter.dart';
import 'package:simple_https_service/simple_https_service.dart';

void main() {
  // グローバルのRetryConfigが、常にリトライする設定になっている状態。
  setUp(() {
    RetryConfig().defaultCondition = (url, res, error) => true;
    ErrorReporterConfig()
      ..maxRetries = 2
      ..baseDelay = Duration.zero
      ..maxJitter = Duration.zero
      ..retryCondition = null;
  });

  test('ErrorReporter ignores global RetryConfig', () async {
    int count = 0;
    final client = MockClient((req) async {
      count++;
      return http.Response('', 500);
    });
    await http.runWithClient(() async {
      final reporter = ErrorReporter()
        ..init(
            endpointUrl: 'https://example.com/errors',
            appName: 'app',
            appVersion: '1.0.0');
      await reporter.reportError('a', null);
      expect(count, 1);

      ErrorReporterConfig().retryCondition = (url, res, error) => true;
      await reporter.reportError('b', null);
      expect(count, 1 + 3);
    }, () => client);
  });

  test('ErrorReporterForNative ignores global RetryConfig', () async {
    // 接続回数だけを数え、TLSハンドシェイクは失敗させる。
    int count = 0;
    final server = await ServerSocket.bind('localhost', 0);
    addTearDown(server.close);
    server.listen((socket) {
      count++;
      socket.destroy();
    });
    final reporter = ErrorReporterForNative()
      ..init(
          endpointUrl: 'https://localhost:${server.port}/errors',
          appName: 'app',
          appVersion: '1.0.0');
    await reporter.reportError('a', null);
    expect(count, 1);

    ErrorReporterConfig().retryCondition = (url, res, error) => true;
    await reporter.reportError('b', null);
    expect(count, 1 + 3);
  });
}
