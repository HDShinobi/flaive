import 'package:flutter_test/flutter_test.dart';
import 'package:lossless_music_download/providers/download_queue_provider.dart';

void main() {
  group('isRateLimitError', () {
    test('matches the real device error string', () {
      expect(
        isRateLimitError(
            'All providers failed. qobuz-web reported HTTP 429 for https://api.zarz.moe/v2/media'),
        isTrue,
      );
    });

    test('matches the various rate-limit phrasings', () {
      expect(isRateLimitError('rate limit exceeded'), isTrue);
      expect(isRateLimitError('error_type: rate_limit'), isTrue);
      expect(isRateLimitError('Too Many Requests'), isTrue);
      expect(isRateLimitError('status 429'), isTrue);
    });

    test('does not match unrelated errors or unrelated numbers', () {
      expect(isRateLimitError(null), isFalse);
      expect(isRateLimitError('checkAvailability failed: not found'), isFalse);
      expect(isRateLimitError('HTTP 404'), isFalse);
      expect(isRateLimitError('downloaded 429 bytes'), isFalse);
    });
  });

  group('isRateLimitError and numbers inside names', () {
    test('does not read a track id as a status', () {
      expect(isRateLimitError('Track 1429: not found'), isFalse);
      expect(isRateLimitError('no match for 88429 for this album'), isFalse);
      expect(isRateLimitError('got 429 for /media'), isTrue);
      expect(isRateLimitError('429: slow down'), isTrue);
    });
  });

  group('shouldRetryRateLimit', () {
    test('retries an ordinary rate limit, by type or by text', () {
      expect(shouldRetryRateLimit(errorType: 'rate_limit', error: 'slow down'),
          isTrue);
      expect(shouldRetryRateLimit(errorType: null, error: 'HTTP 429'), isTrue);
      expect(shouldRetryRateLimit(errorType: 'network', error: 'timeout'),
          isFalse);
    });

    test('leaves alone what the engine already retried itself', () {
      for (final type in [
        'rate_limited',
        'server_busy',
        'clock_skew',
        'transfer_pending',
        'verification_required',
      ]) {
        expect(
          shouldRetryRateLimit(
              errorType: type, error: 'GATEWAY_RATE_LIMITED HTTP 429'),
          isFalse,
          reason: type,
        );
      }
    });

    test('does not retry early when the server asks for over five minutes', () {
      expect(
        shouldRetryRateLimit(
            errorType: 'rate_limit', error: 'HTTP 429 retry-after: 301'),
        isFalse,
      );
      expect(
        shouldRetryRateLimit(
            errorType: 'rate_limit', error: 'HTTP 429 retry-after: 300'),
        isTrue,
      );
    });
  });

  group('foldRetryAfterSeconds', () {
    test('appends a retry-after token the backoff parser can read', () {
      final folded = foldRetryAfterSeconds('HTTP 429', 120);
      expect(folded, 'HTTP 429 retry-after: 120');
      // The whole point: the backend value now drives the backoff (not 30s).
      expect(rateLimitBackoffDelay(folded!).inSeconds, 120);
    });

    test('is a no-op when there is no positive retry-after', () {
      expect(foldRetryAfterSeconds('HTTP 429', 0), 'HTTP 429');
      expect(foldRetryAfterSeconds('HTTP 429', -5), 'HTTP 429');
      expect(foldRetryAfterSeconds(null, 60), isNull);
      expect(foldRetryAfterSeconds('', 60), '');
    });

    test('does not double-append when a retry-after is already present', () {
      expect(foldRetryAfterSeconds('429 retry-after: 45', 60),
          '429 retry-after: 45');
    });
  });

  group('rateLimitBackoffDelay', () {
    test('defaults to 30s when no Retry-After is present', () {
      expect(rateLimitBackoffDelay('HTTP 429').inSeconds, 30);
    });

    test('honours a Retry-After value from the message', () {
      expect(rateLimitBackoffDelay('429, retry-after: 12').inSeconds, 12);
      expect(rateLimitBackoffDelay('Retry-After 45 seconds').inSeconds, 45);
    });

    test('clamps to the 5–300s window', () {
      expect(rateLimitBackoffDelay('retry-after: 1').inSeconds, 5);
      expect(rateLimitBackoffDelay('retry-after: 9999').inSeconds, 300);
    });
  });
}
